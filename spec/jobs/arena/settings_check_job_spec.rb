# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SettingsCheckJob do
  include ActiveSupport::Testing::TimeHelpers

  let(:check) { create(:arena_settings_check) }
  let(:agents) { [] }

  # Each version ends at 100,000 plus a thousand for each version before it.
  def stub_replays
    allow(Arena::ReplayService).to receive(:call) do |agent:, **|
      agents << agent
      yield if block_given?
      instance_double(Arena::Replay::Run, equity: [[Date.new(2025, 3, 28), 100_000 + ((agents.size - 1) * 1000)]], ready_on: nil)
    end
  end

  def levels(side) = agents.map { |agent| agent.config[side].first["threshold"] }

  it "runs the test as it is, then with each number moved, over the same days", :aggregate_failures do
    stub_replays

    described_class.perform_now(check)

    expect(check.reload).to be_status_succeeded
    expect(agents.map { |agent| agent.config["buy"].first["period"] }).to eq([14, 11, 13, 15, 17, *([14] * 7)])
    expect(levels("buy")).to eq([*([30] * 5), 24, 27, 33, 36, *([30] * 3)])
    expect(levels("sell")).to eq([*([90] * 9), 72, 81, 99])
    expect(Arena::ReplayService).to have_received(:call)
      .with(hash_including(starts_on: check.backtest.starts_on, ends_on: check.backtest.data_through)).exactly(12).times
    expect(check.test).to have_attributes(total: 11, better: 11, lowest: 101_000, highest: 111_000)
  end

  context "with a rotation that started as soon as its list had enough prices" do
    let(:weeks) { (Date.new(2019, 1, 4)..Date.new(2025, 3, 28)).select(&:friday?) }
    let(:check) do
      config = Arena::StrategyRegistry.config_for("rotation", { "symbols" => %w[FAST SLOW YOUNG], "top_n" => 1, "months" => 3, "refuge" => "cash" })
      create(:arena_settings_check, backtest: create(:arena_backtest, :succeeded, strategy_key: "rotation", horizon: "continuous", config: config,
                                                                                  starts_on: Date.new(2019, 4, 5), ends_on: weeks.last, data_through: weeks.last))
    end

    before do
      { "FAST" => [weeks, 2], "SLOW" => [weeks, 1], "YOUNG" => [weeks.last(100), 0] }.each do |symbol, (dates, step)|
        seed_asset_values(create(:etf, symbol: symbol), dates) { |_day, i| { close: 100 + (i * step), volume: 1_000 + i } }
      end
      described_class.perform_now(check)
    end

    it "compares what could start with it or soon after, and says how long it waited in cash", :aggregate_failures do
      held, months = check.reload.test.settings

      expect(check.runs.map { |run| run.values_at("field", "step", "ready_on") }).to eq(
        [[nil, nil, "2019-04-05"], ["top_n", 10, "2019-04-05"], ["top_n", 20, "2023-08-11"], ["months", -20, "2019-04-05"],
         ["months", -10, "2019-04-05"], ["months", 10, "2019-05-10"], ["months", 20, "2019-06-07"]]
      )
      expect(check.longest_wait).to eq(35)
      expect(check.test).to have_attributes(total: 4, untried_steps?: true)
      expect(check.test.tried?(held, 20) || check.test.tried?(months, 20)).to be(false)
      expect(check.test.change(held, 10)).to be_negative # half of it in the slower one
      expect(check.test.change(months, 10)).to be_negative # five weeks in cash
    end
  end

  it "stops after a minute and leaves the rest to another job", :aggregate_failures do
    freeze_time
    stub_replays { travel 25.seconds }

    expect { described_class.perform_now(check) }.to have_enqueued_job(described_class).with(check)
    expect(check.reload).to have_attributes(status: "running", test: nil)
    expect(check.runs.size).to eq(3)

    3.times { perform_enqueued_jobs(only: described_class) }
    expect(check.reload).to be_status_succeeded
    expect(agents.size).to eq(12)
  end

  it "shows its progress every few seconds, and the result at the end" do
    freeze_time
    stub_replays { travel 2.seconds }
    allow(check.backtest).to receive(:broadcast_refresh)

    described_class.perform_now(check)

    expect(check.backtest).to have_received(:broadcast_refresh).exactly(5).times # 24 seconds of runs, then the end
  end

  it "marks the check failed after an error, and ignores one already done", :aggregate_failures do
    allow(Arena::ReplayService).to receive(:call).and_raise("no prices")

    2.times { described_class.perform_now(check) }

    expect(check.reload).to be_status_failed
    expect(Arena::ReplayService).to have_received(:call).once
  end

  it "shares the limit of one replay at a time, after the users' tests and before the examples" do
    run = Arena::BacktestJob.new(check.backtest)
    example = Arena::ExampleBacktestJob.new("golden_cross")

    expect(described_class.new(check).concurrency_key).to eq(run.concurrency_key)
    expect(described_class.new(check).priority).to be_between(run.priority.to_i, example.priority).exclusive
  end
end
