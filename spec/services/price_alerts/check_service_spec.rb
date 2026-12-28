# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlerts::CheckService do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:tuesday) { Date.new(2026, 12, 22) }
  let(:apple) { share("AAPL") }

  # A Wednesday at noon in New York, after Tuesday's close at 100.
  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    allow(PriceSources::YahooQuotesService).to receive(:call).and_return([])
  end

  def share(symbol)
    asset = create(:stock, symbol: symbol, currency: "USD")
    seed_asset_values(asset, [tuesday - 1, tuesday]) { { close: 100 } }
    asset.tap(&:refresh_price_cache!)
  end

  def alert_on(asset, price, **)
    build(:price_alert, asset: asset, price: price, armed_at: 1.hour.ago, scale_on: tuesday, closes_from: tuesday + 1, **)
      .tap { |alert| alert.update!(direction: price > 100 ? "rise" : "fall") }
  end

  def source_gives(*quotes) = allow(PriceSources::YahooQuotesService).to receive(:call).and_return(quotes)

  it "returns the alerts whose price is reached, whichever way it goes, and switches them off", :aggregate_failures do
    rise, fall, far = [110, 90, 111].map { |price| alert_on(apple, price) }
    source_gives(live_quote("AAPL", price: 110.0))

    expect(described_class.call).to eq([rise])
    expect(rise.reload).to have_attributes(active: false, reached_price: 110, reached_on: Date.new(2026, 12, 23),
                                           reached_at: Time.current, reached_zone: "America/New_York")
    expect([fall, far].map(&:reload)).to all(have_attributes(active: true, reached_on: nil))

    travel(5.minutes)
    source_gives(live_quote("AAPL", price: 89.5))
    expect(described_class.call).to eq([fall])
  end

  it "returns an alert on a fall to exactly its price" do
    fall = alert_on(apple, 90)
    source_gives(live_quote("AAPL", price: 90.0))

    expect(described_class.call).to eq([fall])
  end

  it "asks for each asset once, and only for prices that are too old", :aggregate_failures do
    [110, 120].each { |price| alert_on(apple, price) }
    alert_on(share("MSFT"), 110)
    publish(live_quote("MSFT", price: 105.0))
    described_class.call

    expect(PriceSources::YahooQuotesService).to have_received(:call).once.with(symbols: ["AAPL"], day: false)
  end

  it "asks for nothing without an active alert" do
    alert_on(apple, 110, active: false)
    described_class.call

    expect(PriceSources::YahooQuotesService).not_to have_received(:call)
  end

  it "ignores a price older than the alert" do
    alert_on(apple, 110, armed_at: 1.minute.ago)
    source_gives(live_quote("AAPL", price: 112.0, at: 2.minutes.ago))

    expect(described_class.call).to be_empty
  end

  describe "a price touched between two checks" do
    let(:morning) { Time.utc(2026, 12, 23, 14, 30) }

    def session(price, low: 99.0, high: 101.0, opens_at: morning, **)
      live_quote("AAPL", price: price, low: low, high: high, opens_at: opens_at, closes_at: opens_at + 6.5.hours, **)
    end

    def set_beside(price, quote, asset: apple)
      publish(quote)
      build(:price_alert, asset: asset, price: price, scale_on: nil)
        .tap { |alert| alert.arm(LiveQuotes::InstrumentPrice.build(asset: asset)) }.tap(&:save!)
    end

    def check(quote, after: 5.minutes)
      travel(after)
      source_gives(quote.with(at: quote.at + after, fetched_at: Time.current))
      described_class.call
    end

    it "counts by the day's high or low, and the price since is kept", :aggregate_failures do
      rise, fall = [102, 98].map { |price| set_beside(price, session(100.0)) }

      expect(check(session(100.5, high: 101.9))).to be_empty
      expect(check(session(100.5, high: 102.3))).to eq([rise])
      expect(rise.reload).to have_attributes(reached_price: 102.3, price_at_check: 100.5, reached_on: tuesday + 1, active: false)
      expect(check(session(99.0, low: 98, high: 102.3))).to eq([fall])
      expect(fall.reload).to have_attributes(reached_price: 98, price_at_check: 99)
    end

    it "is told as the current price while it still holds" do
      alert = set_beside(102, session(100.0))
      check(session(102.1, high: 102.3))

      expect(alert.reload).to have_attributes(reached_price: 102.1, price_at_check: nil)
    end

    it "doesn't count that day if the day had been there before the alert, but does the next one", :aggregate_failures do
      alert = set_beside(102, session(100.0, high: 103.0))
      expect(check(session(100.5, high: 104.0))).to be_empty

      travel_to(morning + 1.day + 9.minutes)
      expect(check(session(100.5, high: 103.0, opens_at: morning + 1.day), after: 0.minutes)).to be_empty
      expect(check(session(100.5, high: 103.0, opens_at: morning + 1.day), after: 1.minute)).to eq([alert])
    end

    it "counts from the opening on for an alert set before it" do
      travel_to(morning - 1.hour)
      alert = set_beside(102, session(100.0, at: morning - 17.5.hours, opens_at: morning - 1.day))
      travel_to(morning + 1.hour)

      expect(check(session(100.5, high: 102.3))).to eq([alert])
    end

    it "counts from the first check on for an alert set in the first minutes", :aggregate_failures do
      travel_to(morning + 5.minutes)
      alert = set_beside(102, session(100.0))

      expect(check(session(100.5, high: 101.9))).to be_empty
      expect(check(session(100.5, high: 102.3))).to eq([alert])
    end

    it "doesn't count until a check made since the alert has seen the day short of it", :aggregate_failures do
      alert = set_beside(102, session(100.0))
      delayed = session(100.5, high: 101.9, at: 15.minutes.ago)

      expect(check(delayed)).to be_empty
      expect(check(session(100.5, high: 102.3))).to be_empty
      expect(check(session(100.5, high: 102.4))).to be_empty
      expect(alert.reload).to be_active
    end

    it "forgets what it saw once the alert is switched on again", :aggregate_failures do
      alert = set_beside(102, session(100.0))
      check(session(100.5, high: 101.9))
      alert.reload.arm(LiveQuotes::InstrumentPrice.build(asset: apple))
      alert.save!

      expect(check(session(100.5, high: 102.3))).to be_empty
    end

    it "can be missed for a currency, whose low and high the source starts over at another hour" do
      euro = create(:foreign_exchange, symbol: "EURUSD=X", currency: "USD")
      seed_asset_values(euro, [tuesday - 1, tuesday]) { { close: 100 } }
      euro.refresh_price_cache!
      set_beside(102, session(100.0).with(symbol: "EURUSD=X"), asset: euro)

      expect([101.9, 102.3].flat_map { |high| check(session(100.5, high: high).with(symbol: "EURUSD=X")) }).to be_empty
    end
  end

  context "without current prices" do
    before { LiveQuotes::Board.pause(15.minutes) }

    it "uses the daily close, once one comes after the alert", :aggregate_failures do
      alert = alert_on(apple, 95)
      apple.update!(current_price: 94)
      expect(described_class.call).to be_empty

      apple.update!(current_price_date: tuesday + 1)
      expect(described_class.call).to eq([alert])
      expect(alert.reload).to have_attributes(reached_price: 94, reached_on: tuesday + 1, reached_at: nil)
    end
  end

  describe "a split" do
    # Ten new shares for one: 100 becomes 10.
    let!(:alerts) { [90, 120].map { |price| alert_on(apple, price) } }

    it "sets nothing off on its day, then moves the prices to the new scale, once", :aggregate_failures do
      source_gives(live_quote("AAPL", price: 10.1, previous_close: 10.0))
      expect(described_class.call).to be_empty

      travel_to(Time.utc(2026, 12, 24, 6))
      seed_asset_values(apple, [tuesday + 1]) { { close: 10.1, stock_splits: 10 } }
      apple.refresh_price_cache!
      2.times { expect(described_class.call).to be_empty }
      expect(alerts.map { |alert| alert.reload.price }).to eq([9, 12])
    end

    it "reaches a price typed before it, even with a newer alert on a market that never closes", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 24, 2))
      bitcoin = create(:crypto, symbol: "BTC-USD", currency: "USD")
      newer = build(:price_alert, asset: bitcoin, price: 120, scale_on: nil)
      newer.arm(LiveQuotes::InstrumentPrice.new(asset: bitcoin, quote: live_quote("BTC-USD", price: 100.0, zone: "UTC")))
      newer.save!
      seed_asset_values(apple, [tuesday + 1]) { { close: 10.1, stock_splits: 10 } }
      apple.refresh_price_cache!
      described_class.call

      expect(newer.scale_on).to eq(tuesday + 2)
      expect(alerts.map { |alert| alert.reload.price }).to eq([9, 12])
    end

    it "leaves alone a price typed beside the new ones" do
      alert = alert_on(apple, 12, scale_on: tuesday + 1)
      seed_asset_values(apple, [tuesday + 1]) { { close: 10.1, stock_splits: 10 } }

      expect { described_class.call }.not_to(change { alert.reload.price })
    end
  end

  describe "a daily close" do
    # Half past five in the afternoon in New York: the session closed at 104, an hour and a half ago.
    def alert_after_the_session(price)
      travel_to(Time.utc(2026, 12, 23, 22, 30))
      closed = live_quote("AAPL", price: 104.0, at: Time.utc(2026, 12, 23, 21), closes_at: Time.utc(2026, 12, 23, 21))
      build(:price_alert, asset: apple, price: price, scale_on: nil)
        .tap { |alert| alert.arm(LiveQuotes::InstrumentPrice.new(asset: apple, quote: closed)) }.tap(&:save!)
    end

    def store_close(date, close)
      LiveQuotes::Board.pause(1.hour)
      seed_asset_values(apple, [date]) { { close: close } }
      apple.refresh_price_cache!
    end

    it "doesn't count if its session was over as the alert was set, and the next one does", :aggregate_failures do
      alert = alert_after_the_session(104.05)
      store_close(tuesday + 1, 104.1)
      expect(described_class.call).to be_empty

      store_close(tuesday + 2, 104.2)
      expect(described_class.call).to eq([alert])
    end
  end

  it "leaves out the close that the source dates a currency on Sundays, for an alert set that evening", :aggregate_failures do
    pound = create(:foreign_exchange, symbol: "GBPUSD=X", current_price: 1.2796, current_price_date: Date.new(2026, 12, 27))
    travel_to(Time.utc(2026, 12, 27, 23, 20))
    evening = live_quote("GBPUSD=X", price: 1.2787, zone: "Europe/London", closes_at: Time.utc(2026, 12, 29))
    alert = build(:price_alert, asset: pound, price: 1.2796)
    alert.arm(LiveQuotes::InstrumentPrice.new(asset: pound, quote: evening))
    alert.save!

    expect(alert.closes_from).to eq(Date.new(2026, 12, 28))
    expect(described_class.call).to be_empty
  end

  it "doesn't set an alert off at a price it read before the alert changed", :aggregate_failures do
    alert = alert_on(apple, 110)
    source_gives(live_quote("AAPL", price: 112.0, at: 1.minute.ago))
    allow(LiveQuotes::NewestPricesService).to receive(:call).and_wrap_original do |newest_prices, assets|
      newest_prices.call(assets).tap do
        beside = LiveQuotes::InstrumentPrice.new(asset: apple, quote: live_quote("AAPL", price: 105.0))
        PriceAlert.find(alert.id).change_price("111", beside)
      end
    end

    expect(described_class.call).to be_empty
    expect(alert.reload).to have_attributes(price: 111, direction: "rise", active: true)
  end

  it "goes on after an alert that fails" do
    broken, fine = [105, 106].map { |price| alert_on(apple, price) }
    source_gives(live_quote("AAPL", price: 110.0))
    allow(PriceAlert).to receive(:waiting).and_return(instance_double(ActiveRecord::Relation, includes: [broken, fine]))
    allow(broken).to receive(:claim!).and_raise(ActiveRecord::LockWaitTimeout)

    expect(described_class.call).to eq([fine])
  end
end
