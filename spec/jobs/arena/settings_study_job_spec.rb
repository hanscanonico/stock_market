# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SettingsStudyJob do
  let(:test) { Arena::Example.find("200_day_average", "SPY") }

  before { allow(Arena::SettingsStudyService).to receive(:call) }

  it "runs a test that was never run, or not for a week", :aggregate_failures do
    described_class.perform_now("200_day_average", "SPY")
    create(:arena_setting_result, :with_moves, created_at: 7.days.ago)
    described_class.perform_now("200_day_average", "SPY")

    expect(Arena::SettingsStudyService).to have_received(:call).twice do |example:|
      expect(example.key).to eq(test.key)
    end
  end

  it "runs a recent test that lacks one of the moved numbers, such as after its rules changed" do
    create(:arena_setting_result, :with_moves, created_at: 1.day.ago)
    Arena::SettingResult.where(step: 10).update_all(value: 150)

    described_class.perform_now("200_day_average", "SPY")

    expect(Arena::SettingsStudyService).to have_received(:call).once
  end

  it "skips a test renewed while its job was waiting, one without numbers, and one that no longer exists" do
    create(:arena_setting_result, :with_moves, created_at: 1.day.ago)

    [%w[200_day_average SPY], %w[macd_crossover SPY], %w[200_day_average TSLA]].each { |key| described_class.perform_now(*key) }

    expect(Arena::SettingsStudyService).not_to have_received(:call)
  end

  it "shares the limit of one replay at a time, after the stop-loss tests" do
    job = described_class.new("200_day_average", "SPY")
    stop_loss = Arena::StopLossStudyJob.new("200_day_average", "SPY")

    expect(job.concurrency_key).to eq(stop_loss.concurrency_key)
    expect(job.priority).to be > stop_loss.priority # the lowest goes first
  end
end
