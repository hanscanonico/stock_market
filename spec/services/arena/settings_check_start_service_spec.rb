# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SettingsCheckStartService do
  let(:backtest) { create(:arena_backtest, :own_rules) }

  def start(test = backtest) = described_class.call(backtest: test.reload)

  it "queues the check once, however many times it is asked for" do
    checks = nil

    expect { checks = Array.new(2) { start } }.to have_enqueued_job(Arena::SettingsCheckJob).once
    expect(checks).to all(eq(backtest.reload.settings_check))
  end

  it "gives the check that another request started since the test was read" do
    expect(backtest.settings_check).to be_nil
    started = start(Arena::Backtest.find(backtest.id))

    expect(described_class.call(backtest: backtest)).to eq(started)
  end

  it "waits for the user's other check, not for someone else's", :aggregate_failures do
    create(:arena_settings_check)
    create(:arena_settings_check, backtest: create(:arena_backtest, :own_rules, user: backtest.user))

    expect(start).to be_nil
    Arena::SettingsCheck.update_all(updated_at: 1.hour.ago) # as left by a server that was killed
    expect(start).to be_status_running
  end

  it "takes a failed check up where it stopped, and keeps a finished one", :aggregate_failures do
    check = create(:arena_settings_check, :succeeded, backtest: backtest)
    expect { start }.not_to have_enqueued_job
    expect(check.reload.runs.size).to eq(12)

    check.update!(status: "failed", runs: check.runs.first(5))
    expect { start }.to have_enqueued_job(Arena::SettingsCheckJob).with(check)
    expect(check.reload).to be_status_running
    expect(check.missing.size).to eq(7)
  end

  it "runs everything again on another day, whose prices may differ" do
    check = create(:arena_settings_check, status: "failed", backtest: backtest, runs: [{ "step" => nil, "final_value" => 1.0 }])
    check.update_columns(updated_at: 1.day.ago)

    start

    expect(check.reload).to have_attributes(status: "running", runs: [])
  end

  it "refuses a test without numbers, and one whose versions would take too long", :aggregate_failures do
    expect(start(create(:arena_backtest, :succeeded))).to be_nil

    backtest.update!(started_at: backtest.finished_at - 3.minutes)
    expect(start).to be_nil
    expect(Arena::SettingsCheck.count).to eq(0)
  end
end
