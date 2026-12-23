# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SettingsStudyService do
  let(:example) { Arena::Example.find("200_day_average", "SPY") }
  let(:days) { (Date.new(2023, 9, 1)..Date.new(2025, 4, 30)).select(&:on_weekday?) }

  def results = Arena::SettingResult.where(example.key).index_by(&:step)

  # Rises, then falls to between its 160-day average and its 240-day one, and recovers.
  before do
    seed_asset_values(create(:etf, symbol: "SPY"), days) do |date, i|
      close = 100 + (i * 0.5)
      close *= 0.85 if date.between?(Date.new(2025, 2, 3), Date.new(2025, 2, 14))
      { open: close, close: close }
    end
    create(:arena_backtest, :example, example_key: "200_day_average", example_symbol: "SPY",
                                      starts_on: Date.new(2025, 1, 6), data_through: Date.new(2025, 4, 30))
  end

  it "stores the test with its usual number and with each moved one, over the example's own days", :aggregate_failures do
    described_class.call(example: example)

    expect(results.keys).to contain_exactly(nil, -20, -10, 10, 20)
    expect(results.values).to all(have_attributes(starts_on: Date.new(2025, 1, 6), data_through: Date.new(2025, 4, 30)))
    expect(results[nil].setting).to be_nil
    expect(results[20].setting).to eq(Arena::Setting.new(indicator: "sma", field: "period", value: 200))
  end

  it "trades on the moved number, even one the form doesn't offer", :aggregate_failures do
    described_class.call(example: example)

    expect(results[-20].final_value).to be < results[nil].final_value
    expect(results[20].final_value).to be > results[-20].final_value
  end

  it "gives the usual rules the result of the example itself" do
    agent = Arena::Agent.new(strategy_key: "custom_rules", horizon: Arena::Agent::CONTINUOUS, public: true,
                             config: Arena::StrategyRegistry.config_for("custom_rules", example.config))
    run = Arena::ReplayService.call(agent: agent, starts_on: Date.new(2025, 1, 6), ends_on: Date.new(2025, 4, 30))

    described_class.call(example: example)

    expect(results[nil].final_value).to eq(run.equity.last.last.round(2))
  end

  it "replaces its own last results and no others" do
    other = create(:arena_setting_result, example_symbol: "QQQ")
    2.times { described_class.call(example: example) }

    expect(Arena::SettingResult.where(example.key).count).to eq(5)
    expect(Arena::SettingResult.exists?(other.id)).to be(true)
  end

  it "waits for the example to have a result" do
    Arena::Backtest.delete_all

    expect { described_class.call(example: example) }.not_to change(Arena::SettingResult, :count)
  end
end
