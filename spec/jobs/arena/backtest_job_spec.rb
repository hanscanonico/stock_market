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
