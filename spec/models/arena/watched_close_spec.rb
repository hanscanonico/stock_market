# frozen_string_literal: true

require "rails_helper"

# docs/adr/0068-watched-instruments.md: a rule reads the last close of the watched instrument known when the traded
# asset's own close is fixed, and one older than a weekend and a weekday counts as missing. Both engines follow it.
RSpec.describe Arena::WatchedClose do
  let(:us_holiday) { Date.new(2025, 1, 20) }
  let(:silent) { (Date.new(2025, 2, 3)..Date.new(2025, 2, 7)).to_a }

  let!(:vix) { create(:asset, symbol: "^VIX", currency: "USD", assetable: build(:assets_index)) }
  let!(:us_share) { create(:stock, symbol: "AAPL", currency: "USD") }
  let!(:euro_share) { create(:stock, symbol: "AIR.PA", currency: "EUR") }
  let!(:tokyo_share) { create(:asset, symbol: "^N225", currency: "JPY", assetable: build(:assets_index)) }
  let!(:coin) { create(:crypto, symbol: "COIN-USD") }

  def rule(threshold, watch: "^VIX")
    Arena::Rule.build("indicator_kind" => "price", "comparator" => "is_above", "threshold" => threshold,
                      "watch" => watch)
  end

  # Each close is the day of the month, so the threshold tells which close a rule read.
  def seed_vix(missing: [])
    dates = (Date.new(2024, 12, 2)..Date.new(2025, 2, 28)).select(&:on_weekday?) - [us_holiday] - silent
    seed_asset_values(vix, dates - missing) { |date, _i| { close: date.day, open: date.day } }
  end

  describe ".through" do
    it "reads the same date of a market that closes earlier or in the same session, the date before otherwise" do
      on = Date.new(2025, 1, 10)
      aggregate_failures do
        expect(described_class.through(vix, us_share, on)).to eq(on)
        expect(described_class.through(vix, coin, on)).to eq(on)
        expect(described_class.through(vix, euro_share, on)).to eq(on - 1)
        expect(described_class.through(vix, tokyo_share, on)).to eq(on - 1)
        expect(described_class.through(tokyo_share, us_share, on)).to eq(on)
        expect(described_class.through(coin, us_share, on)).to eq(on - 1)
      end
    end

    it "reads the date before where neither market is known to close first all year" do
      on = Date.new(2025, 4, 7)
      currency = build(:foreign_exchange, symbol: "EURUSD=X", currency: "USD")
      sydney = build(:asset, symbol: "^AXJO", currency: "AUD", assetable: build(:assets_index))
      hong_kong = build(:asset, symbol: "^HSI", currency: "HKD", assetable: build(:assets_index))
      aggregate_failures do
        expect(described_class.through(euro_share, tokyo_share, on)).to eq(on - 1)
        expect(described_class.through(currency, us_share, on)).to eq(on - 1)
        expect(described_class.through(coin, currency, on)).to eq(on - 1)
        expect(described_class.through(currency, coin, on)).to eq(on - 1)
        expect(described_class.through(hong_kong, sydney, on)).to eq(on - 1)
        expect(described_class.through(sydney, hong_kong, on)).to eq(on)
        expect(described_class.through(tokyo_share, sydney, on)).to eq(on - 1)
      end
    end
  end

  describe ".fresh?" do
    it "counts a close as known for a weekend and one weekday, and missing after" do
      friday = Date.new(2025, 1, 17)
      aggregate_failures do
        expect(described_class.fresh?(friday, Date.new(2025, 1, 19))).to be(true)
        expect(described_class.fresh?(friday, Date.new(2025, 1, 20))).to be(true)
        expect(described_class.fresh?(friday, Date.new(2025, 1, 21))).to be(false)
        expect(described_class.fresh?(nil, Date.new(2025, 1, 21))).to be(false)
      end
    end
  end

  shared_examples "an engine that reads the last known close" do
    # [day, threshold, asset, expected state], in the order a replay visits them.
    let(:cases) do
      [[Date.new(2025, 1, 10), 9.5, us_share, :holds],
       [Date.new(2025, 1, 10), 9.5, coin, :holds],
       [Date.new(2025, 1, 10), 9.5, euro_share, :does_not_hold],
       [Date.new(2025, 1, 10), 9.5, tokyo_share, :does_not_hold],
       [Date.new(2025, 1, 11), 9.5, coin, :holds],
       [Date.new(2025, 1, 12), 10.5, coin, :does_not_hold],
       [us_holiday, 16.5, euro_share, :holds],
       [us_holiday, 16.5, coin, :holds],
       [Date.new(2025, 2, 3), 30.5, euro_share, :holds],
       [Date.new(2025, 2, 4), 30.5, euro_share, :holds],
       [Date.new(2025, 2, 4), 30.5, coin, :cant_tell],
       [Date.new(2025, 2, 5), 30.5, euro_share, :cant_tell],
       [Date.new(2025, 2, 10), 9.5, us_share, :holds],
       [Date.new(2025, 2, 10), 9.5, euro_share, :cant_tell]]
    end

    it "answers from the close each traded asset could know" do
      seed_vix
      market = build_market
      aggregate_failures do
        cases.each do |day, threshold, asset, expected|
          condition = rule(threshold)
          state = market.signals([asset], [condition], on: day).fetch([condition, asset])
          expect(state).to eq(expected), "#{asset.symbol} on #{day} above #{threshold}: #{state}"
        end
      end
    end

    it "can't tell on a day the watched market was open without a close, and reads the last one on its holiday" do
      seed_vix(missing: [Date.new(2025, 1, 15)])
      seed_asset_values(us_share, (Date.new(2024, 12, 2)..Date.new(2025, 2, 28)).select(&:on_weekday?) - [us_holiday])
      market = build_market
      states = [[Date.new(2025, 1, 14), 13.5], [Date.new(2025, 1, 15), 13.5], [us_holiday, 16.5]].map do |day, threshold|
        condition = rule(threshold)
        market.signals([us_share, euro_share], [condition], on: day).transform_keys { it.last.symbol }
      end
      expect(states).to eq([{ "AAPL" => :holds, "AIR.PA" => :does_not_hold }, { "AAPL" => :cant_tell, "AIR.PA" => :holds },
                            { "AAPL" => :holds, "AIR.PA" => :holds }])
    end

    # A round's first day trades at the last close, so the coin's Friday close, set after the share's, must not decide
    # a Saturday's purchase.
    it "reads what the last close of an asset closed that day could know" do
      seed_asset_values(us_share, (Date.new(2024, 12, 2)..Date.new(2025, 2, 28)).select(&:on_weekday?) - [us_holiday])
      [coin, tokyo_share].each do |asset|
        seed_asset_values(asset, (Date.new(2024, 12, 2)..Date.new(2025, 2, 28)).to_a) { |date, _i| { close: date.day, open: date.day } }
      end
      closes_read = [[Date.new(2025, 1, 17), "COIN-USD", 16], [Date.new(2025, 1, 18), "COIN-USD", 16],
                     [us_holiday, "COIN-USD", 16], [us_holiday, "^N225", 17], [Date.new(2025, 1, 21), "COIN-USD", 20]]
      markets = Hash.new { |built, watch| built[watch] = build_market(watch: watch) }

      aggregate_failures do
        closes_read.each do |day, watch, close|
          conditions = [rule(close - 0.5, watch: watch), rule(close + 0.5, watch: watch)]
          states = markets[watch].signals([us_share], conditions, on: day).values
          expect(states).to eq(%i[holds does_not_hold]), "#{watch} on #{day}, not read at #{close}: #{states}"
        end
      end
    end

    it "can't tell for an instrument that is gone" do
      seed_vix
      condition = rule(1, watch: "GONE")
      expect(build_market(watch: "GONE").signals([us_share], [condition], on: Date.new(2025, 1, 10)).values)
        .to eq([:cant_tell])
    end
  end

  describe "the live engine" do
    def build_market(**) = Arena::StoredMarket.new

    it_behaves_like "an engine that reads the last known close"
  end

  describe "the replay" do
    def build_market(watch: "^VIX")
      config = { "symbols" => %w[AAPL], "buy" => [rule(1, watch: watch).to_config] }
      agent = Arena::Agent.new(strategy_key: "custom_rules", horizon: "continuous",
                               config: Arena::StrategyRegistry.config_for("custom_rules", config))
      Arena::Replay::Market.new(agent: agent, starts_on: Date.new(2025, 1, 2), ends_on: Date.new(2025, 2, 28))
    end

    it_behaves_like "an engine that reads the last known close"
  end
end
