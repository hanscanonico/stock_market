# frozen_string_literal: true

require "rails_helper"

# The guard of docs/adr/0013-arena-backtest-engine.md: both engines run the same rules, so they keep the same books.
RSpec.describe Arena::ReplayService do
  let(:starts_on) { Date.new(2024, 12, 2) }
  let(:ends_on) { Date.new(2025, 3, 14) }
  let(:history_from) { Date.new(2024, 8, 1) }

  def walk(seed, dates, start: 100.0, drift: 0.0)
    rng = Random.new(seed)
    close = start
    dates.to_h do |date|
      close *= 1 + drift + ((rng.rand - 0.5) * 0.06)
      [date, { open: close.round(4), close: close.round(4), volume: rng.rand(1_000..9_000_000) }]
    end
  end

  def weekdays(from, to) = (from..to).reject { |date| date.saturday? || date.sunday? }

  def seed_walk(asset, dates, seed:, **walk_options)
    bars = walk(seed, dates, **walk_options)
    seed_asset_values(asset, dates) { |date, _i| bars[date] }
  end

  def seed_market
    weekdays_all = weekdays(history_from, ends_on)
    8.times do |n|
      seed_walk(create(:stock, symbol: "S#{n}", currency: "USD"), weekdays_all, seed: n, drift: (n - 4) * 0.002)
    end
    seed_euro_stock_priced_from(Date.new(2025, 1, 20))
    seed_walk(create(:stock, symbol: "LATE"), weekdays(Date.new(2025, 2, 3), ends_on), seed: 30, drift: 0.02)
    seed_walk(create(:stock, symbol: "STALE"), weekdays(history_from, Date.new(2025, 2, 7)), seed: 40, drift: 0.04)
    seed_cryptos
    seed_commodities(weekdays_all)
    seed_jump_on(Date.new(2025, 2, 12))
    seed_cash_takeover(closed_on: Date.new(2025, 2, 3))
  end

  def seed_cash_takeover(closed_on:)
    bars = seed_walk(create(:stock, symbol: "GONE"), weekdays(history_from, closed_on - 1), seed: 80, drift: 0.02)
    stub_const("AssetTakeover::REGISTRY", { "GONE" => AssetTakeover.new(symbol: "GONE", closed_on: closed_on,
                                                                        cash_per_share: bars.last.close.to_d) })
  end

  def fee_free_sells(symbol)
    Arena::Trade.joins(:asset).where(assets: { symbol: symbol }, side: "sell", fee: 0)
  end

  def seed_cryptos
    every_day = (history_from..ends_on).to_a
    seed_walk(create(:crypto, symbol: "COIN-USD"), every_day, seed: 50, drift: 0.004)
    seed_walk(create(:crypto, symbol: "TOKEN-USD"), every_day, seed: 51, drift: -0.002)
  end

  def seed_commodities(dates)
    %w[GC=F SI=F CL=F].each_with_index do |symbol, n|
      seed_walk(create(:asset, symbol: symbol, assetable: build(:assets_commodity)), dates, seed: 70 + n)
    end
  end

  def seed_jump_on(date)
    bars = seed_walk(create(:stock, symbol: "JUMP"), weekdays(history_from, ends_on), seed: 60, drift: 0.003)
    bars.find { |bar| bar.date == date }.update!(open: 2_000, close: 2_000, high: 2_000)
  end

  def seed_euro_stock_priced_from(first_rate_on)
    euro_stock = create(:stock, symbol: "AIR.PA", currency: "EUR")
    seed_walk(euro_stock, weekdays(history_from, ends_on), seed: 20, drift: 0.01)
    pair = create(:asset, symbol: "EURUSD=X", currency: "USD",
                          assetable: build(:assets_foreign_exchange, base_currency: "EUR", quote_currency: "USD"))
    seed_walk(pair, weekdays(first_rate_on, ends_on), seed: 21, start: 1.08)
  end

  def book(rounds)
    rounds.map do |round|
      {
        round: round.to_h.slice(:horizon, :started_on, :ends_on, :status, :starting_cash, :cash_balance, :final_value,
                                :return_pct, :fees_paid, :trades_count),
        trades: round.trades.map(&:to_h),
        snapshots: round.snapshots
      }
    end
  end

  def live_book(agent)
    rounds = agent.rounds.order(:started_on).includes(:snapshots, trades: :asset).to_a
    rounds.each { |round| round.association(:trades).target.sort_by!(&:id) }
    book(rounds.map { |round| Arena::Replay::RoundResult.from(round) })
  end

  def advance_live(agents)
    days = Assets::Value.where(date: starts_on..ends_on).distinct.order(:date).pluck(:date)
    job = Arena::DailyJob.new
    days.each { |day| agents.each { |agent| job.send(:advance, agent, day) } }
  end

  def replay_each(agents)
    agents.map do |agent|
      replica = Arena::Agent.new(agent.attributes.slice("strategy_key", "horizon", "config", "public"))
      [agent, described_class.call(agent: replica, starts_on: starts_on, ends_on: ends_on)]
    end
  end

  def expect_same_books(runs)
    runs.each do |agent, run|
      expect(book(run.rounds)).to eq(live_book(agent)), "#{agent.strategy_key}/#{agent.horizon} diverged"
    end
  end

  it "keeps the same books as the live engine advanced day by day" do
    seed_market
    agents = [
      create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 3 }),
      create(:arena_agent, strategy_key: "random_monkey", horizon: "week", config: { "top_n" => 4 }),
      create(:arena_agent, strategy_key: "oversold_rsi", horizon: "month", config: { "top_n" => 3, "max_rsi" => 60 }),
      create(:arena_agent, strategy_key: "dog_of_week", horizon: "month", config: { "top_n" => 2 }),
      create(:arena_agent, strategy_key: "all_weather", horizon: "year", config: { "top_n" => 3 }),
      create(:arena_agent, strategy_key: "bollinger_breakout", horizon: "week", config: { "top_n" => 2 }),
      create(:arena_agent, strategy_key: "market_baseline", horizon: "month", config: { "top_n" => 4 }),
      create(:arena_agent, strategy_key: "goldbug", horizon: "week"),
      create(:arena_agent, strategy_key: "crypto_degen", horizon: "week")
    ]
    advance_live(agents)
    runs = replay_each(agents)

    aggregate_failures do
      expect_same_books(runs)
      expect(runs.flat_map { |_agent, run| run.skips.keys }.uniq)
        .to contain_exactly("missing_fx_rate", "implausible_move")
      expect(fee_free_sells("GONE")).to exist
      expect(fee_free_sells("STALE")).to exist
      expect(runs.select { |agent, _run| agent.horizon == "year" }.flat_map { |_agent, run| run.settled_rounds })
        .not_to be_empty
    end
  end

  context "with users' own rules" do
    def rulebook(**overrides)
      { "category" => "stock", "rank_by" => "weakest", "top_n" => 3,
        "buy" => [{ "indicator_kind" => "rsi", "period" => 9, "output" => "value", "comparator" => "is_below",
                    "threshold" => 45 }],
        "sell" => [{ "indicator_kind" => "sma", "period" => 20, "output" => "value", "comparator" => "crosses_below",
                     "compare_kind" => "price" }] }.merge(overrides.stringify_keys)
    end

    let(:trend) do
      [{ "indicator_kind" => "ema", "period" => 20, "output" => "value", "comparator" => "is_below",
         "compare_kind" => "price" },
       { "indicator_kind" => "atr", "period" => 14, "output" => "value", "comparator" => "is_above", "threshold" => 0 }]
    end

    it "keeps the same books as the live engine, whatever chunk the signals were computed over" do
      stub_const("Arena::Replay::Market::CHUNK_DAYS", 25)
      seed_market
      agents = [
        create(:arena_agent, strategy_key: "custom_rules", horizon: "month", config: rulebook),
        create(:arena_agent, strategy_key: "custom_rules", horizon: "continuous", public: false, user: create(:user),
                             config: rulebook(buy: trend, sell: [], rank_by: "strongest", category: nil)),
        create(:arena_agent, strategy_key: "custom_rules", horizon: "month",
                             config: rulebook(buy: trend, sell: [], stop_loss: 4, take_profit: 6)),
        create(:arena_agent, strategy_key: "custom_rules", horizon: "month",
                             config: rulebook(buy: trend, sell: [], trailing_stop: 5))
      ]
      advance_live(agents)
      runs = replay_each(agents)

      aggregate_failures do
        expect_same_books(runs)
        expect(runs.map { |_agent, run| run.rounds.sum(&:trades_count) }).to all(be > 10)
      end
    end
  end

  context "with rules that watch another instrument" do
    let(:us_holidays) { [Date.new(2025, 1, 20), Date.new(2025, 2, 17)] }
    let(:us_silent) { (Date.new(2025, 3, 3)..Date.new(2025, 3, 6)).to_a }

    def watched(comparator, threshold, symbol = "^VIX")
      { "indicator_kind" => "price", "comparator" => comparator, "threshold" => threshold, "watch" => symbol }
    end

    # A fear gauge closed on US holidays and silent for four weekdays, when its rules can't tell, an Asian index, a coin.
    def seed_watched
      weekdays_all = weekdays(history_from, ends_on)
      seed_walk(create(:asset, symbol: "^VIX", currency: "USD", assetable: build(:assets_index)),
                weekdays_all - us_holidays - us_silent, seed: 90, start: 20.0)
      seed_walk(create(:asset, symbol: "^N225", currency: "JPY", assetable: build(:assets_index)),
                weekdays_all - [Date.new(2025, 2, 11)], seed: 91, start: 38_000.0)
      seed_walk(create(:crypto, symbol: "BTC-USD"), (history_from..ends_on).to_a, seed: 92)
    end

    it "keeps the same books as the live engine, across markets that close at other hours and on other days" do
      stub_const("Arena::Replay::Market::CHUNK_DAYS", 25)
      seed_market
      seed_watched
      agents = [
        create(:arena_agent, strategy_key: "custom_rules", horizon: "continuous", public: false, user: create(:user),
                             config: { "category" => "crypto", "top_n" => 2,
                                       "buy" => [watched("is_above", 14.8)], "sell" => [watched("is_below", 14.4)] }),
        create(:arena_agent, strategy_key: "custom_rules", horizon: "month",
                             config: { "symbols" => ["AIR.PA"], "buy" => [watched("is_above", 14.6)] }),
        # Its rounds of February and March open on a Saturday, a day the coin has a close and the shares don't.
        create(:arena_agent, strategy_key: "custom_rules", horizon: "month",
                             config: { "symbols" => %w[S5 S6],
                                       "buy" => [watched("is_above", 100, "BTC-USD")
                                                 .merge("compare_kind" => "sma", "compare_period" => 5,
                                                        "compare_output" => "value").except("threshold")] }),
        create(:arena_agent, strategy_key: "custom_rules", horizon: "continuous", public: false, user: create(:user),
                             config: { "category" => "stock", "top_n" => 3, "rank_by" => "strongest",
                                       "buy" => [{ "indicator_kind" => "price", "comparator" => "is_above",
                                                   "compare_kind" => "sma", "compare_period" => 10,
                                                   "compare_output" => "value", "watch" => "^N225" },
                                                 { "indicator_kind" => "rsi", "period" => 9, "output" => "value",
                                                   "comparator" => "is_below", "threshold" => 60 }] })
      ]
      advance_live(agents)
      runs = replay_each(agents)

      aggregate_failures do
        expect_same_books(runs)
        expect(runs.map { |_agent, run| run.rounds.sum(&:trades_count) }).to all(be > 4)
      end
    end
  end

  context "with fixed mixes" do
    def create_mixes
      user = create(:user, :pro)
      { "continuous" => mix_config("month", "S1" => 40, "COIN-USD" => 30, "GC=F" => 20),
        "year" => mix_config("month", "S2" => 50, "GONE" => 25, "JUMP" => 25),
        "month" => mix_config("never", "S3" => 60, "STALE" => 40),
        "two_months" => mix_config("quarter", "S6" => 30, "AIR.PA" => 70) }.map do |horizon, config|
        create(:arena_agent, strategy_key: "fixed_mix", horizon: horizon, config: config, user: user, public: horizon != "continuous")
      end
    end

    it "keeps the same books as the live engine, through sales in part and further purchases", :aggregate_failures do
      seed_market
      agents = create_mixes
      advance_live(agents)
      runs = replay_each(agents)

      expect_same_books(runs)
      expect(Arena::Position.where.not(restated_from: nil)).to exist
      expect(runs.map { |_agent, run| run.rounds.sum(&:trades_count) }).to all(be >= 4)
    end
  end

  context "with rotations" do
    def create_rotations
      user = create(:user, :pro)
      listed = { "top_n" => 2, "months" => 2 }
      { "continuous" => { **listed, "symbols" => %w[S0 S1 S7 COIN-USD], "rebalance" => "week", "refuge" => "GC=F" },
        "year" => { **listed, "symbols" => %w[S2 S5 GONE LATE STALE], "rebalance" => "month", "refuge" => "cash" },
        "two_months" => { **listed, "symbols" => %w[S0 S3 AIR.PA JUMP], "rebalance" => "week" } }.map do |horizon, config|
        create(:arena_agent, strategy_key: "rotation", horizon: horizon, config: config, user: user, public: horizon != "continuous")
      end
    end

    it "keeps the same books as the live engine, whatever chunk the closes were loaded in", :aggregate_failures do
      stub_const("Arena::Replay::Market::CHUNK_DAYS", 25)
      seed_market
      agents = create_rotations
      advance_live(agents)
      runs = replay_each(agents)

      expect_same_books(runs)
      expect(runs.map { |_agent, run| run.rounds.sum(&:trades_count) }).to all(be >= 6)
      expect(fee_free_sells("GONE").or(fee_free_sells("STALE"))).to exist
    end
  end

  context "with bars loaded in many small chunks and trimmed to a short tail" do
    before do
      stub_const("Arena::Replay::Market::CHUNK_DAYS", 9)
      stub_const("Arena::Replay::Market::KEEP_ROWS", 8)
    end

    it "still keeps the same books for strategies whose window fits the tail" do
      seed_market
      agents = [
        create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 3 }),
        create(:arena_agent, strategy_key: "random_monkey", horizon: "week", config: { "top_n" => 4 }),
        create(:arena_agent, strategy_key: "dog_of_week", horizon: "month", config: { "top_n" => 2 })
      ]
      advance_live(agents)

      aggregate_failures { expect_same_books(replay_each(agents)) }
    end
  end
end
