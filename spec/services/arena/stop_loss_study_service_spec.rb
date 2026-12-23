# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StopLossStudyService do
  let(:example) { Arena::Example.find("200_day_average", "SPY") }
  let(:days) { (Date.new(2024, 1, 1)..Date.new(2025, 4, 30)).select(&:on_weekday?) }

  def results = Arena::StopLossResult.where(example.key).index_by(&:stop_loss)

  # Rises, then falls 12% in three days, still above its 200-day average, and recovers.
  before do
    seed_asset_values(create(:etf, symbol: "SPY"), days) do |date, i|
      close = 100 + (i * 0.5)
      close *= 0.88 if date.between?(Date.new(2025, 2, 3), Date.new(2025, 2, 14))
      { open: close, close: close }
    end
    create(:arena_backtest, :example, example_key: "200_day_average", example_symbol: "SPY",
                                      starts_on: Date.new(2025, 1, 6), data_through: Date.new(2025, 4, 30))
  end

  it "stores the test without a stop-loss and with each one, over the example's own days", :aggregate_failures do
    described_class.call(example: example)

    expect(results.keys).to contain_exactly(nil, 5, 10, 20)
    expect(results.values).to all(have_attributes(starts_on: Date.new(2025, 1, 6), data_through: Date.new(2025, 4, 30)))
    expect(results[20].final_value).to eq(results[nil].final_value)
    expect(results[5].final_value).to be < results[nil].final_value
    expect(results[nil].max_drawdown_pct).to be_between(-13, -10)
  end

  it "replaces its own last results and no others" do
    other = create(:arena_stop_loss_result, example_symbol: "QQQ")
    2.times { described_class.call(example: example) }

    expect(Arena::StopLossResult.where(example.key).count).to eq(4)
    expect(Arena::StopLossResult.exists?(other.id)).to be(true)
  end

  it "waits for the example to have a result" do
    Arena::Backtest.delete_all

    expect { described_class.call(example: example) }.not_to change(Arena::StopLossResult, :count)
  end
end
