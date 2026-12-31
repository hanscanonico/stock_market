# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketDataQualityCheckJob do
  include ActiveSupport::Testing::TimeHelpers

  let(:asset) { create(:stock, symbol: "AAPL") }
  let(:yesterday) { Date.current - 1 }

  before do
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
  end

  def expect_alert(message)
    expect(Sentry).to have_received(:capture_message).once.with("#{described_class.name}: #{message}", level: :error)
  end

  def store_bar(date, close:, open: close, high: close, low: close, volume: 1_000, stock_splits: 0.0,
                dividends: 0.0, stored_at: Time.current)
    travel_to(stored_at) do
      create(:stock_value, asset: asset, date: date, open: open, high: high, low: low, close: close, volume: volume,
                           stock_splits: stock_splits, dividends: dividends)
    end
  end

  it "stays quiet about sound bars stored since yesterday" do
    store_bar(yesterday - 1, close: 100.0, stored_at: 2.days.ago)
    store_bar(yesterday, close: 101.0, low: 99.0, high: 102.0)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "alerts on a new bar with a zero price" do
    store_bar(yesterday, close: 100.0, open: 0.0, low: 0.0)

    described_class.perform_now

    expect_alert("zero prices: AAPL #{yesterday}")
  end

  it "alerts on a new bar whose close is outside the day's range" do
    store_bar(yesterday, close: 105.0).update_columns(open: 100.0, low: 99.0, high: 102.0)

    described_class.perform_now

    expect_alert("closes outside the day's range: AAPL #{yesterday}")
  end

  { "above the high" => 100.02, "below the low" => 98.98 }.each do |side, close|
    it "alerts on a close 0.02% #{side}" do
      store_bar(yesterday, close: 100.0, low: 99.0).update_columns(close: close)

      described_class.perform_now

      expect_alert("closes outside the day's range: AAPL #{yesterday}")
    end
  end

  { "above the high" => 100.005, "below the low" => 98.995 }.each do |side, close|
    it "accepts a close 0.005% #{side}" do
      store_bar(yesterday, close: 100.0, low: 99.0).update_columns(close: close)

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end
  end

  it "alerts on a one-day move over 50% with no split recorded" do
    store_bar(yesterday - 1, close: 100.0, stored_at: 2.days.ago)
    store_bar(yesterday, close: 4.0)

    described_class.perform_now

    expect_alert("moves over 50% with no split: AAPL #{yesterday} (-96.0%)")
  end

  context "with a company that went bankrupt" do
    let(:asset) { create(:stock, symbol: "GOEVQ") }

    { "active" => 22_344, "untraded" => 0 }.each do |kind, volume|
      it "accepts a move over 50% on an #{kind} day, one tick of its price" do
        store_bar(yesterday - 1, close: 0.0003, stored_at: 2.days.ago)
        store_bar(yesterday, close: 0.0001, volume: volume)

        described_class.perform_now

        expect(Sentry).not_to have_received(:capture_message)
      end
    end
  end

  it "accepts a one-day move over 50% on a recorded split" do
    store_bar(yesterday - 1, close: 100.0, stored_at: 2.days.ago)
    store_bar(yesterday, close: 4.0, stock_splits: 25.0)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  describe "a move on a spin-off or merger day" do
    def store_split(ratio, close:)
      store_bar(yesterday - 1, close: 100.0, stored_at: 2.days.ago)
      store_bar(yesterday, close: close, stock_splits: ratio)
      described_class.perform_now
    end

    [1.319, 0.8757, 2.793, 0.77, 1.25].each do |ratio|
      it "alerts on a move over 15% with a split of #{ratio}" do
        store_split(ratio, close: 161.0)

        expect_alert("moves over 15% on an uneven split, as a spin-off or merger: AAPL #{yesterday} (+61.0%)")
      end
    end

    [2.0, 0.05, 1.5, 0.125].each do |ratio|
      it "accepts a big move with an ordinary split of #{ratio}" do
        store_split(ratio, close: 78.0)

        expect(Sentry).not_to have_received(:capture_message)
      end
    end

    it "accepts a move of 15% with an uneven split" do
      store_split(1.319, close: 115.0)

      expect(Sentry).not_to have_received(:capture_message)
    end
  end

  describe "a move on the day of a large payout" do
    def store_payout(dividends, close:)
      store_bar(yesterday - 1, close: 100.0, stored_at: 2.days.ago)
      store_bar(yesterday, close: close, dividends: dividends)
      described_class.perform_now
    end

    it "alerts on a move over 8% on a payout over 8% of the price" do
      store_payout(24.56, close: 120.0)

      expect_alert("moves over 8% on a payout over 8% of the price: AAPL #{yesterday} (+20.0%)")
    end

    it "alerts on a fall too" do
      store_payout(10.0, close: 91.0)

      expect_alert("moves over 8% on a payout over 8% of the price: AAPL #{yesterday} (-9.0%)")
    end

    {
      "a move of 8%" => [10.0, 108.0],
      "a payout of 8% of the price before it" => [8.69, 115.0],
      "an ordinary payout" => [1.0, 115.0]
    }.each do |condition, (dividends, close)|
      context "with #{condition}" do
        it "stays quiet" do
          store_payout(dividends, close: close)

          expect(Sentry).not_to have_received(:capture_message)
        end
      end
    end

    it "reports a move over 50% once, as a move with no split" do
      store_payout(10.0, close: 160.0)

      expect_alert("moves over 50% with no split: AAPL #{yesterday} (+60.0%)")
    end
  end

  it "alerts on a new bar more than 31 days after the one before it" do
    store_bar(yesterday - 32, close: 100.0, stored_at: 2.days.ago)
    store_bar(yesterday, close: 101.0)

    described_class.perform_now

    expect_alert("gaps over 31 days: AAPL #{yesterday - 32} to #{yesterday}")
  end

  it "accepts a new bar 31 days after the one before it" do
    store_bar(yesterday - 31, close: 100.0, stored_at: 2.days.ago)
    store_bar(yesterday, close: 101.0)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "reports a bar in the check that follows its sync, and not again the next morning" do
    store_bar(yesterday - 1, close: 100.0, open: 0.0, low: 0.0, stored_at: yesterday.in_time_zone.change(hour: 5, min: 30))

    [yesterday, Date.current].each do |day|
      travel_to(day.in_time_zone.change(hour: 6, min: 20)) { described_class.perform_now }
    end

    expect_alert("zero prices: AAPL #{yesterday - 1}")
  end

  it "reports a bar stored right after yesterday's check" do
    store_bar(yesterday - 1, close: 100.0, open: 0.0, low: 0.0, stored_at: yesterday.in_time_zone.change(hour: 6, min: 21))

    travel_to(Date.current.in_time_zone.change(hour: 6, min: 20)) { described_class.perform_now }

    expect_alert("zero prices: AAPL #{yesterday - 1}")
  end

  { 10 => "", 11 => ", 1 more" }.each do |count, ending|
    it "lists ten bars at most (#{count} with a problem)" do
      symbols = Array.new(count) { |i| format("ZERO%02d", i) }
      symbols.each { |symbol| create(:stock_value, asset: create(:stock, symbol: symbol), date: yesterday, open: 0.0, low: 0.0) }

      described_class.perform_now

      expect_alert("zero prices: #{symbols.first(10).map { |symbol| "#{symbol} #{yesterday}" }.join(', ')}#{ending}")
    end
  end

  it "leaves the old history a first import brings alone" do
    store_bar(Date.current - 20, close: 105.0).update_columns(open: 100.0, low: 99.0, high: 102.0)
    store_bar(yesterday, close: 104.0)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "leaves bars stored before yesterday's run alone" do
    store_bar(yesterday - 1, close: 100.0, open: 0.0, low: 0.0, stored_at: 2.days.ago)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "alerts on a configured symbol whose newest bar is over 10 days old" do
    store_bar(Date.current - 11, close: 100.0, stored_at: 11.days.ago)

    described_class.perform_now

    expect_alert("stale symbols: AAPL since #{Date.current - 11}")
  end

  it "leaves a symbol no longer configured alone" do
    asset.update!(symbol: "RETIRED")
    store_bar(Date.current - 11, close: 100.0, stored_at: 11.days.ago)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "joins every problem into one alert" do
    store_bar(Date.current - 11, close: 100.0, stored_at: 11.days.ago)
    create(:stock_value, asset: create(:stock, symbol: "MSFT"), date: yesterday, open: 0.0, high: 50.0, low: 0.0,
                         close: 50.0)

    described_class.perform_now

    expect_alert("zero prices: MSFT #{yesterday}; stale symbols: AAPL since #{Date.current - 11}")
  end

  describe "a single price with no trades" do
    def store_untraded_jump(close: 120.0, previous: true, **bar)
      store_bar(yesterday - 1, close: 100.0, stored_at: 2.days.ago) if previous
      store_bar(yesterday, close: close, volume: 0, **bar)
      described_class.perform_now
    end

    it "alerts on a stock" do
      store_untraded_jump

      expect_alert("moves over 10% on a day with no trades: AAPL #{yesterday} (+20.0%)")
    end

    context "with an ETF" do
      let(:asset) { create(:etf, symbol: "SPY") }

      it "alerts" do
        store_untraded_jump

        expect_alert("moves over 10% on a day with no trades: SPY #{yesterday} (+20.0%)")
      end
    end

    it "reports a move over 50% once, as a move with no split" do
      store_untraded_jump(close: 160.0)

      expect_alert("moves over 50% with no split: AAPL #{yesterday} (+60.0%)")
    end

    {
      "some volume" => { volume: 1 },
      "a price range within the day" => { low: 119.0 },
      "a move of exactly 10%" => { close: 110.0 },
      "a recorded split" => { stock_splits: 2.0 },
      "no previous bar" => { previous: false }
    }.each do |condition, bar|
      context "with #{condition}" do
        it "stays quiet" do
          store_untraded_jump(**bar)

          expect(Sentry).not_to have_received(:capture_message)
        end
      end
    end

    context "with a commodity" do
      let(:asset) { create(:commodity, symbol: "OJ=F") }

      it "stays quiet" do
        store_untraded_jump

        expect(Sentry).not_to have_received(:capture_message)
      end
    end
  end

  describe "a session with no trades at an unchanged price" do
    let(:asset) { create(:stock, symbol: "MSFT") }

    def store_idle_session(close: 100.0, **bar)
      store_bar(yesterday - 1, close: 100.0, stored_at: 2.days.ago)
      store_bar(yesterday, close: close, volume: 0, **bar)
      described_class.perform_now
    end

    it "alerts, since the company may have been bought out" do
      store_idle_session

      expect_alert("no trades and no move, as after a buyout: MSFT #{yesterday}")
    end

    {
      "one share traded" => { volume: 1 },
      "a price range within the day" => { low: 99.0 },
      "a small move" => { close: 100.5 }
    }.each do |condition, bar|
      context "with #{condition}" do
        it "stays quiet" do
          store_idle_session(**bar)

          expect(Sentry).not_to have_received(:capture_message)
        end
      end
    end

    context "with a company already known to be gone" do
      let(:asset) { create(:stock, symbol: "BIGGQ") }

      it "stays quiet" do
        store_idle_session

        expect(Sentry).not_to have_received(:capture_message)
      end
    end

    context "with a takeover on record" do
      def record_takeover(closed_on)
        deal = AssetTakeover.new(symbol: "MSFT", closed_on: closed_on, cash_per_share: 100.to_d)
        stub_const("AssetTakeover::REGISTRY", { "MSFT" => deal })
      end

      it "stays quiet from its closing day" do
        record_takeover(yesterday)
        store_idle_session

        expect(Sentry).not_to have_received(:capture_message)
      end

      it "still alerts about a session before it" do
        record_takeover(yesterday + 1)
        store_idle_session

        expect_alert("no trades and no move, as after a buyout: MSFT #{yesterday}")
      end
    end

    context "with a currency pair, which never reports volume" do
      let(:asset) { create(:foreign_exchange, symbol: "EURUSD=X") }

      it "stays quiet" do
        store_idle_session

        expect(Sentry).not_to have_received(:capture_message)
      end
    end
  end
end
