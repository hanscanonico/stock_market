# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetSyncRun do
  describe ".start!" do
    it "opens a running run for a non-empty batch" do
      run = described_class.start!(source: "schedule", category: "stock", only_synced: false, total_count: 5)
      expect(run).to be_status_running
      expect(run.finished_at).to be_nil
    end

    it "completes an empty run immediately" do
      run = described_class.start!(source: "admin", category: nil, only_synced: true, total_count: 0)
      expect(run).to be_status_completed
      expect(run.finished_at).to be_present
    end
  end

  describe "#record_outcome!" do
    let(:run) { create(:asset_sync_run, total_count: 2) }

    it "tallies a success" do
      run.record_outcome!(succeeded: true)
      expect(run.succeeded_count).to eq(1)
      expect(run).to be_status_running
    end

    it "tallies a failure" do
      run.record_outcome!(succeeded: false)
      expect(run.failed_count).to eq(1)
    end

    it "completes the run once every asset has reported" do
      run.record_outcome!(succeeded: true)
      run.record_outcome!(succeeded: false)
      expect(run).to be_status_completed
      expect(run.finished_at).to be_present
      expect(run.failed_count).to eq(1)
    end

    it "does not re-stamp finished_at if an extra outcome arrives after completion" do
      run.record_outcome!(succeeded: true)
      run.record_outcome!(succeeded: true)
      finished_at = run.finished_at
      expect(run).to be_status_completed

      run.record_outcome!(succeeded: false)
      expect(run.finished_at).to eq(finished_at)
      expect(run.failed_count).to eq(1)
    end
  end

  describe ".stalled" do
    it "surfaces long-running runs that never reported all outcomes" do
      stalled = create(:asset_sync_run, :stalled)
      create(:asset_sync_run, total_count: 3)
      create(:asset_sync_run, :completed)
      expect(described_class.stalled).to contain_exactly(stalled)
    end
  end
end
