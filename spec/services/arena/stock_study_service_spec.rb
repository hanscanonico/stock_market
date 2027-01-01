# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StockStudyService do
  let(:days) { (Date.new(2024, 1, 1)..Date.new(2025, 4, 30)).select(&:on_weekday?) }
  let(:window) { Date.new(2025, 1, 6)..Date.new(2025, 4, 30) }

  def results = Arena::StockResult.where(example_symbol: "KO").index_by(&:example_key)

  # Rises, then loses half its value in a slide that a trend follower leaves.
  before do
    seed_asset_values(create(:stock, symbol: "KO"), days) do |date, i|
      close = 100 + (i * 0.5)
      close -= (date - Date.new(2025, 2, 3)).to_i * 3 if date > Date.new(2025, 2, 3)
      { open: close, close: close }
    end
  end

  it "stores every strategy next to holding the stock over the same days", :aggregate_failures do
    described_class.call(symbol: "KO", days: window)

    expect(results.keys).to match_array(Arena::RuleTemplate.all.map(&:key))
    expect(results.values).to all(have_attributes(starts_on: window.first, data_through: window.last))
    held = Assets::Value.where(date: [window.first, window.last]).order(:date).pluck(:close)
    expect(results["200_day_average"].holding_value).to be_within(1).of(100_000 * held.last / held.first)
    expect(results["200_day_average"].holding_max_drawdown_pct).to be < -50
  end

  it "gives what a strategy that left the slide kept, and how long it was invested", :aggregate_failures do
    described_class.call(symbol: "KO", days: window)

    trend = results["200_day_average"]
    expect(trend.final_value).to be > trend.holding_value
    expect(trend.max_drawdown_pct).to be > trend.holding_max_drawdown_pct
    expect(trend.days_invested_pct).to be_between(30, 90)
    expect(trend).to have_attributes(closed_trades_count: 1, winning_trades_count: 0)
  end

  it "stores beside a strategy that fell less the mix of the stock and cash that fell as much", :aggregate_failures do
    described_class.call(symbol: "KO", days: window)

    trend = results["200_day_average"]
    held = Arena::Benchmark.series(Arena::Replay::Market.trading_days(window).pluck(:date), symbol: "KO")
    mix = Arena::SameFall.mix(held, share_pct: trend.same_fall_share_pct)
    expect(mix.max_drawdown).to be_within(0.5).of(trend.max_drawdown_pct)
    expect(trend.same_fall_value).to be_within(0.01).of(mix.final_value)
    expect(Arena::StockResult.same_fall_due).to be_empty
  end

  it "keeps what each month left, to the dollar, to draw the strategy beside the stock", :aggregate_failures do
    described_class.call(symbol: "KO", days: window)

    trend = results["200_day_average"]
    expect(trend.month_end_values.size).to eq(4)
    expect(trend.month_end_values.last).to eq(trend.final_value.round)
    expect(trend.holding_month_end_values.last).to eq(trend.holding_value.round)
    january = Assets::Value.where(date: [window.first, Date.new(2025, 1, 31)]).order(:date).pluck(:close)
    expect(trend.holding_month_end_values.first).to be_within(1).of(100_000 * january.last / january.first)
  end

  it "takes the trading costs out of what a strategy made" do
    described_class.call(symbol: "KO", days: window)
    with_costs = results["200_day_average"].final_value
    allow(Arena::FeeSchedule).to receive(:for).and_return(Arena::FeeSchedule::FRICTIONLESS)
    described_class.call(symbol: "KO", days: window)

    expect(results["200_day_average"].final_value).to be > with_costs
  end

  context "with weeks without a price" do
    it "keeps the last results, and doesn't fail" do
      last = create(:arena_stock_result, example_key: "golden_cross")
      Assets::Value.where(date: Date.new(2025, 3, 3)..Date.new(2025, 3, 20)).delete_all

      expect { described_class.call(symbol: "KO", days: window) }.not_to change(Arena::StockResult, :pluck)
      expect(Arena::StockResult.exists?(last.id)).to be(true)
    end
  end

  it "replaces the stock's last results, and leaves the others alone", :aggregate_failures do
    old = create(:arena_stock_result, example_key: "golden_cross", final_value: 1)
    other = create(:arena_stock_result, example_symbol: "PEP")

    described_class.call(symbol: "KO", days: window)

    expect(Arena::StockResult.exists?(old.id)).to be(false)
    expect(Arena::StockResult.exists?(other.id)).to be(true)
  end
end
