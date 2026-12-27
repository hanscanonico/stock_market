# frozen_string_literal: true

require "rails_helper"

RSpec.describe DatabaseBackupCheckJob do
  before do
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
  end

  it "says nothing while last night's backup is there" do
    DatabaseBackup.create!(name: "vantageledger_2026-12-26_0115.dump", created_at: 30.hours.ago)
    DatabaseBackup.create!(name: "vantageledger_2026-12-27_0115.dump", created_at: 6.hours.ago)
    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "names the last good backup once a night has left none" do
    DatabaseBackup.create!(name: "vantageledger_2026-12-25_0115.dump", created_at: 54.hours.ago)
    DatabaseBackup.create!(name: "vantageledger_2026-12-26_0115.dump", created_at: 30.hours.ago)
    described_class.perform_now

    expect(Sentry).to have_received(:capture_message).once.with(
      "DatabaseBackupCheckJob: no database backup that restores in 26 hours",
      level: :error, extra: { newest: "vantageledger_2026-12-26_0115.dump" }
    )
  end

  it "speaks up if there has never been one" do
    described_class.perform_now

    expect(Sentry).to have_received(:capture_message).once
  end
end
