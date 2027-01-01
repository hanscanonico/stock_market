# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ExampleBacktestsJob do
  include ActiveJob::TestHelper

  it "queues one replay for each example and classic strategy that is missing or old" do
    create(:arena_backtest, :classic, example_key: "permanent")
    create(:arena_backtest, :example, example_key: "golden_cross")
    create(:arena_backtest, :example, example_key: "breakout", finished_at: 8.days.ago)
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY")

    described_class.perform_now

    queued = enqueued_jobs.select { |job| job["job_class"] == "Arena::ExampleBacktestJob" }
    expect(queued.pluck("arguments")).to match_array(
      Arena::RuleTemplate.all.map(&:key).product([nil, *Arena::Example::ASSETS]) - [["golden_cross", nil], %w[breakout SPY]] +
        Arena::RuleTemplate.every.select(&:fixed?).map(&:key).product([nil]) + (Arena::Classic.all.map(&:id) - ["permanent"]).product([nil])
    )
    expect(queued.pluck("queue_name")).to all(eq("backtests"))
  end

  it "queues the test of a famous strategy once all its funds have prices, and again once it should start elsewhere" do
    %w[SPY SHY].each { |symbol| seed_asset_values(create(:etf, symbol: symbol), [Date.new(2025, 3, 3), Date.new(2025, 3, 4)]) }
    create(:arena_backtest, :book, example_key: "book_ninety_ten", starts_on: Date.new(2025, 3, 3))

    described_class.perform_now

    expect(enqueued_jobs.pluck("arguments")).to include(["book_ninety_ten", nil])
  end

  it "queues the stop-loss tests of single assets that are missing or a week old" do
    create(:arena_exit_limit_result, :with_limits, example_key: "golden_cross", created_at: 5.days.ago)
    create(:arena_exit_limit_result, :with_limits, example_key: "breakout", created_at: 7.days.ago)

    described_class.perform_now

    queued = enqueued_jobs.select { |job| job["job_class"] == "Arena::ExitLimitStudyJob" }
    expect(queued.pluck("arguments")).to match_array(
      Arena::RuleTemplate.all.map(&:key).product(Arena::Example::ASSETS) - [%w[golden_cross SPY]]
    )
  end

  it "queues the tests of other numbers that are missing or a week old, for the strategies that have some" do
    create(:arena_setting_result, :with_moves, example_symbol: "SPY", created_at: 5.days.ago)
    create(:arena_setting_result, :with_moves, example_symbol: "QQQ", created_at: 7.days.ago)

    described_class.perform_now

    queued = enqueued_jobs.select { |job| job["job_class"] == "Arena::SettingsStudyJob" }
    expect(queued.pluck("arguments")).to match_array(
      (Arena::RuleTemplate.all.map(&:key) - %w[macd_crossover supertrend ichimoku_cloud]).product(Arena::Example::ASSETS) -
        [%w[200_day_average SPY]]
    )
  end

  it "queues the US stocks that are due" do
    allow(Arena::StockResult).to receive(:due_symbols).and_return(%w[KO PEP])

    expect { described_class.perform_now }
      .to have_enqueued_job(Arena::StockStudyJob).with("KO").and have_enqueued_job(Arena::StockStudyJob).with("PEP")
  end

  it "renews a single asset's test once a newer close is stored" do
    create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY", finished_at: 8.days.ago)
    spy = Asset.find_by!(symbol: "SPY")
    allow(Arena::Example).to receive(:all).and_return([Arena::Example.find("breakout", "SPY")])
    allow(Arena::Classic).to receive(:all).and_return([])
    spy.asset_values.where("date > ?", Date.new(2025, 4, 30)).delete_all
    expect { described_class.perform_now }.not_to have_enqueued_job(Arena::ExampleBacktestJob)

    create(:stock_value, asset: spy, date: Date.new(2025, 5, 1))
    expect { described_class.perform_now }.to have_enqueued_job(Arena::ExampleBacktestJob).with("breakout", "SPY")
  end

  it "waits for a first price, and renews a result that doesn't say how far it goes" do
    run = create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY")
    spy = Asset.find_by!(symbol: "SPY")
    example = Arena::Example.find("breakout", "SPY")
    run.update!(data_through: nil)
    spy.update!(current_price_date: nil)
    expect(example).not_to be_due

    spy.update!(current_price_date: Date.new(2025, 4, 30))
    expect(example).to be_due
  end

  it "shares the users' limit of one replay at a time" do
    user_run = Arena::BacktestJob.new(create(:arena_backtest))

    expect(Arena::ExampleBacktestJob.new("breakout").concurrency_key).to eq(user_run.concurrency_key)
  end

  it "lets a user's run go before the examples still waiting" do
    user_run = Arena::BacktestJob.new(create(:arena_backtest))

    expect(Arena::ExampleBacktestJob.new("breakout").priority).to be > user_run.priority.to_i # the lowest goes first
  end

  it "skips an example renewed while its job was waiting" do
    create(:arena_backtest, :example, example_key: "breakout")
    ran = []
    allow(Arena::ExampleBacktestService).to receive(:call) { |example:| ran << example.key.values }

    [["breakout"], %w[golden_cross KO], %w[golden_cross SPY], ["ivy", nil], ["gone", nil]]
      .each { |key| Arena::ExampleBacktestJob.perform_now(*key) }

    expect(ran).to eq([%w[golden_cross SPY], ["ivy", nil]])
  end

  it "is scheduled every day" do
    options = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))
                                              .dig("production", "arena_example_backtests")
    task = SolidQueue::RecurringTask.from_configuration("arena_example_backtests", **options.symbolize_keys)

    expect(task).to be_valid
    expect(task.next_time_after(Time.utc(2026, 12, 22, 12))).to eq(Time.utc(2026, 12, 23, 11))
  end
end
