# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ExitLimitStudyService do
  let(:example) { Arena::Example.find("200_day_average", "SPY") }
  let(:days) { (Date.new(2024, 1, 1)..Date.new(2025, 4, 30)).select(&:on_weekday?) }

  def results = Arena::ExitLimitResult.where(example.key).index_by(&:limit)

  # Rises, then falls 12% in a day, still above its 200-day average, and recovers.
  before do
    seed_asset_values(create(:etf, symbol: "SPY"), days) do |date, i|
      close = 100 + (i * 0.5)
      close *= 0.88 if date.between?(Date.new(2025, 2, 3), Date.new(2025, 2, 14))
      { open: close, close: close }
    end
    create(:arena_backtest, :example, example_key: "200_day_average", example_symbol: "SPY",
                                      starts_on: Date.new(2025, 1, 6), data_through: Date.new(2025, 4, 30))
  end

  it "stores the test without a limit and with each one, over the example's own days", :aggregate_failures do
    described_class.call(example: example)

    expect(results.keys).to contain_exactly(nil, *Arena::ExitLimitResult::LIMITS)
    expect(results.values).to all(have_attributes(starts_on: Date.new(2025, 1, 6), data_through: Date.new(2025, 4, 30)))
    expect(results[[:stop_loss, 20]].final_value).to eq(results[nil].final_value)
    expect(results[[:stop_loss, 5]].final_value).to be < results[nil].final_value
    expect(results[nil].max_drawdown_pct).to be_between(-13, -10)
  end

  it "sells once the target is reached, then waits, and changes nothing below it", :aggregate_failures do
    described_class.call(example: example)

    expect(results[[:take_profit, 10]].final_value).to be_between(109_900, 111_000)
    expect(results[[:take_profit, 10]].final_value).to be < results[nil].final_value
    expect(results[[:take_profit, 20]].final_value).to eq(results[nil].final_value)
  end

  it "adds a trailing stop to the strategy's own exit, which would otherwise give way to it", :aggregate_failures do
    sells = []
    allow(Arena::ReplayService).to receive(:call).and_wrap_original do |replay, **run|
      sells << run[:agent].rulebook.sell.map { |rule| rule.displayed.comparator }
      replay.call(**run)
    end

    described_class.call(example: example)

    expect(sells).to eq([["is_below"]] * 10)
    expect(results[[:trailing_stop, 20]].final_value).to eq(results[nil].final_value)
    expect(results[[:trailing_stop, 10]].final_value).to be < results[nil].final_value
  end

  it "replaces its own last results and no others" do
    other = create(:arena_exit_limit_result, example_symbol: "QQQ")
    2.times { described_class.call(example: example) }

    expect(Arena::ExitLimitResult.where(example.key).count).to eq(10)
    expect(Arena::ExitLimitResult.exists?(other.id)).to be(true)
  end

  it "waits for the example to have a result" do
    Arena::Backtest.delete_all

    expect { described_class.call(example: example) }.not_to change(Arena::ExitLimitResult, :count)
  end
end
