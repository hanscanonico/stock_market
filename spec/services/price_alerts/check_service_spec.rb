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
    build(:price_alert, asset: asset, price: price, armed_at: 1.hour.ago, scale_on: tuesday, **)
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

    it "leaves alone a price typed beside the new ones" do
      alert = alert_on(apple, 12, scale_on: tuesday + 1)
      seed_asset_values(apple, [tuesday + 1]) { { close: 10.1, stock_splits: 10 } }

      expect { described_class.call }.not_to(change { alert.reload.price })
    end
  end

  it "goes on after an alert that fails", :aggregate_failures do
    broken, fine = [105, 106].map { |price| alert_on(apple, price) }
    source_gives(live_quote("AAPL", price: 110.0))
    allow(PriceAlert).to receive(:active).and_return(double_of([broken, fine]))
    allow(broken).to receive(:claim!).and_raise(ActiveRecord::LockWaitTimeout)

    expect(described_class.call).to eq([fine])
  end

  def double_of(alerts) = instance_double(ActiveRecord::Relation, includes: alerts)
end
