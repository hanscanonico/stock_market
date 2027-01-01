# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::BacktestJob do
  let(:backtest) { create(:arena_backtest) }

  before do
    dates = (Date.new(2025, 2, 3)..Date.new(2025, 3, 28)).reject { |date| date.saturday? || date.sunday? }
    3.times do |n|
      seed_asset_values(create(:stock, symbol: "S#{n}"), dates) do |_date, i|
        close = 100 + (i * (n + 1)) + (i.odd? ? n : -n)
        { open: close, close: close }
      end
    end
  end

  it "stores each replayed round and the run's summary" do
    described_class.perform_now(backtest)
    backtest.reload

    expect(backtest).to be_status_succeeded
    expect(backtest.rounds.map(&:started_on)).to eq([Date.new(2025, 3, 3), Date.new(2025, 3, 10),
                                                     Date.new(2025, 3, 17), Date.new(2025, 3, 24)])
    expect(backtest.rounds.last.status).to eq("open")
    expect(backtest.rounds.first.trades.first).to include("side" => "buy", "symbol" => a_string_starting_with("S"))
    expect(backtest).to have_attributes(rounds_count: 3, data_through: Date.new(2025, 3, 28))
    first_day_fees = backtest.rounds.first.trades.select { |t| t["executed_on"] == "2025-03-03" }.sum { |t| t["fee"].to_d }
    expect(backtest.equity.first).to eq(["2025-03-03", (100_000 - first_day_fees).round(2).to_f])
    expect(backtest.trade_record).to be_nil
  end

  context "with a start in the middle of a week" do
    let(:backtest) { create(:arena_backtest, starts_on: Date.new(2025, 3, 5)) }

    it "keeps the cut first round in the table but leaves it out of the rounds counted" do
      described_class.perform_now(backtest)
      backtest.reload

      expect(backtest.rounds.map(&:started_on)).to eq([Date.new(2025, 3, 5), Date.new(2025, 3, 10),
                                                       Date.new(2025, 3, 17), Date.new(2025, 3, 24)])
      counted = backtest.rounds.select { |round| round.status == "settled" }.drop(1).map(&:return_pct)
      expect(backtest).to have_attributes(rounds_count: 2, winning_rounds_count: counted.count(&:positive?),
                                          best_round_pct: counted.max, worst_round_pct: counted.min,
                                          average_round_pct: counted.sum / 2)
    end
  end

  context "with a start the day after a Monday on which nothing had a price" do
    let(:backtest) { create(:arena_backtest, starts_on: Date.new(2025, 3, 11)) }

    it "counts the first round as a full one" do
      Assets::Value.where(date: Date.new(2025, 3, 10)).delete_all

      described_class.perform_now(backtest)

      expect(backtest.reload).to have_attributes(rounds_count: 2)
      expect(backtest.rounds.first.started_on).to eq(Date.new(2025, 3, 11))
    end
  end

  { "a month" => ["month", "2025-02-10", 0], "two weeks" => ["two_weeks", "2025-03-03", 1] }.each do |length, (horizon, monday, full_rounds)|
    context "with a start on a Monday inside a block of #{length}" do
      let(:backtest) { create(:arena_backtest, horizon: horizon, starts_on: Date.iso8601(monday)) }

      it "leaves the cut first round out of the rounds counted" do
        described_class.perform_now(backtest)

        expect(backtest.reload.rounds.count(&:status_settled?)).to eq(full_rounds + 1)
        expect(backtest).to have_attributes(rounds_count: full_rounds)
      end
    end
  end

  context "with a single settled round, cut by the start" do
    let(:backtest) { create(:arena_backtest, starts_on: Date.new(2025, 3, 19), ends_on: Date.new(2025, 3, 26)) }

    it "counts no round and has no best, worst or average" do
      described_class.perform_now(backtest)
      backtest.reload

      expect(backtest.rounds.map(&:status)).to eq(%w[settled open])
      expect(backtest).to have_attributes(rounds_count: 0, winning_rounds_count: 0, best_round_pct: nil,
                                          worst_round_pct: nil, average_round_pct: nil, total_return_pct: be_present)
    end
  end

  context "with data that ends before the first round settles" do
    let(:backtest) do
      create(:arena_backtest, starts_on: Date.new(2025, 3, 24), ends_on: Date.new(2025, 3, 31),
                              data_through: Date.new(2025, 3, 28))
    end

    it "counts no round" do
      described_class.perform_now(backtest)

      expect(backtest.reload).to have_attributes(status: "succeeded", rounds_count: 0, average_round_pct: nil)
    end
  end

  it "values an equal split of the strategy's list over the same window" do
    described_class.perform_now(backtest)
    backtest.reload

    expect(backtest.even_split_size).to eq(3)
    expect(backtest.even_split.first).to eq(["2025-03-03", 100_000.0])
    expect(backtest.even_split.last.first).to eq("2025-03-28")
  end

  it "draws the run against buy-and-hold of SPY over the same days" do
    spy = create(:etf, symbol: "SPY")
    { Date.new(2025, 2, 28) => 400, Date.new(2025, 3, 14) => 420, Date.new(2025, 3, 28) => 440 }.each do |date, close|
      create(:stock_value, asset: spy, date: date, base_price: close)
    end

    described_class.perform_now(backtest)
    backtest.reload

    expect(backtest.benchmark_symbol).to eq("SPY")
    expect(backtest.benchmark.map(&:first)).to eq(backtest.equity.map(&:first))
    expect(backtest.benchmark.first).to eq(["2025-03-03", 100_000.0])
    expect(backtest.benchmark.last).to eq(["2025-03-28", 110_000.0])
    expect(backtest.benchmark_return_pct).to eq(10)
  end

  it "stores the mix of the benchmark and cash that fell as much, from the series it stores", :aggregate_failures do
    spy = create(:etf, symbol: "SPY")
    { Date.new(2025, 2, 28) => 400, Date.new(2025, 3, 14) => 100, Date.new(2025, 3, 28) => 440 }.each do |date, close|
      create(:stock_value, asset: spy, date: date, base_price: close)
    end

    described_class.perform_now(backtest)
    backtest.reload

    expect(backtest.same_fall_share_pct).to be_between(0, 100)
    expect(backtest.slice(:same_fall_share_pct, :same_fall_value).symbolize_keys)
      .to eq(Arena::SameFall.new(fall_pct: backtest.max_drawdown_pct, benchmark: backtest.benchmark).columns)
  end

  context "with a benchmark that has no price on the first day" do
    it "keeps its symbol and an empty series" do
      create(:stock_value, asset: create(:etf, symbol: "SPY"), date: Date.new(2025, 3, 10), base_price: 400)

      described_class.perform_now(backtest)

      expect(backtest.reload).to have_attributes(benchmark_symbol: "SPY", benchmark: [])
    end
  end

  it "reports the completed run to the funnel" do
    allow(Funnel::TrackService).to receive(:call)

    described_class.perform_now(backtest)

    expect(Funnel::TrackService).to have_received(:call)
      .with(hash_including(user: backtest.user, event: :backtest_completed))
  end

  it "never recomputes a finished run" do
    backtest.update!(status: "succeeded")
    allow(Arena::ReplayService).to receive(:call)

    described_class.perform_now(backtest)

    expect(Arena::ReplayService).not_to have_received(:call)
  end

  context "with a chosen asset that stopped trading while the run waited" do
    it "still finishes, so its owner can start another" do
      rule = { "indicator_kind" => "rsi", "period" => 14, "output" => "value", "comparator" => "is_above", "threshold" => 1.0 }
      waiting = create(:arena_backtest, strategy_key: "custom_rules",
                                        config: { "top_n" => 1, "symbols" => ["S1"], "buy" => [rule] })
      Asset.where(symbol: "S1").update_all(asset_values_count: 0)

      described_class.perform_now(waiting)

      expect(waiting.reload).to be_finished
    end
  end

  context "with a replay that raises" do
    it "marks the run failed and keeps its rounds empty" do
      allow(Arena::ReplayService).to receive(:call).and_raise(StandardError, "boom")

      described_class.perform_now(backtest)

      expect(backtest.reload).to have_attributes(status: "failed", error: "boom")
      expect(backtest.rounds).to be_empty
    end
  end
end
