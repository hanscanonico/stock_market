# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::RecordSyncSuccessService do
  let(:asset) { create(:stock, symbol: "OUTCM") }
  let(:data_updated_events) { OutboxEvent.where(event_type: OutboxEvent::ASSET_DATA_UPDATED, aggregate_id: asset.id) }

  it "records the attempt with its data horizon, tallies the run and emits one data-updated event" do
    create(:stock_value, asset: asset, date: Date.new(2024, 1, 2))
    run = create(:asset_sync_run, total_count: 1)

    described_class.call(asset, attempt_number: 2, run_id: run.id)

    attempt = AssetSyncAttempt.find_by!(symbol: "OUTCM")
    expect(attempt).to be_status_succeeded
    expect(attempt.attempt_number).to eq(2)
    expect(attempt.data_through).to eq(Date.new(2024, 1, 2))
    expect(run.reload.succeeded_count).to eq(1)
    expect(data_updated_events.count).to eq(1)
  end

  context "with an attempt row that cannot be written" do
    before { allow(AssetSyncAttempt).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, "db blip") }

    it "still emits the data-updated event without raising" do
      expect { described_class.call(asset) }.not_to raise_error
      expect(data_updated_events.count).to eq(1)
    end
  end

  context "with an outbox event that cannot be written" do
    before do
      allow(OutboxEvent).to receive(:record_asset_data_updated!).and_raise(ActiveRecord::StatementInvalid, "db blip")
    end

    it "keeps the attempt row without raising" do
      expect { described_class.call(asset) }.not_to raise_error
      expect(AssetSyncAttempt.find_by!(symbol: "OUTCM")).to be_status_succeeded
    end
  end
end
