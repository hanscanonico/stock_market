# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ExitLimitStudyJob do
  let(:test) { Arena::Example.find("golden_cross", "SPY") }

  before { allow(Arena::ExitLimitStudyService).to receive(:call) }

  it "runs a test that was never run, or not for a week", :aggregate_failures do
    described_class.perform_now("golden_cross", "SPY")
    create(:arena_exit_limit_result, :with_limits, created_at: 7.days.ago)
    described_class.perform_now("golden_cross", "SPY")

    expect(Arena::ExitLimitStudyService).to have_received(:call).twice do |example:|
      expect(example.key).to eq(test.key)
    end
  end

  it "runs a recent test that lacks one of the limits" do
    create(:arena_exit_limit_result, :with_limits, created_at: 1.day.ago)
    Arena::ExitLimitResult.find_by(trailing_stop: 5).destroy!

    described_class.perform_now("golden_cross", "SPY")

    expect(Arena::ExitLimitStudyService).to have_received(:call).once
  end

  it "skips a test renewed while its job was waiting, and one that no longer exists" do
    create(:arena_exit_limit_result, :with_limits, created_at: 1.day.ago)

    described_class.perform_now("golden_cross", "SPY")
    described_class.perform_now("golden_cross", "KO")

    expect(Arena::ExitLimitStudyService).not_to have_received(:call)
  end

  it "shares the limit of one replay at a time, after the users' runs and the examples" do
    job = described_class.new("golden_cross", "SPY")
    example = Arena::ExampleBacktestJob.new("golden_cross")

    expect(job.concurrency_key).to eq(example.concurrency_key)
    expect(job.priority).to be > example.priority # the lowest goes first
  end
end
