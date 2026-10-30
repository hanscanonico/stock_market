# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::RecordSyncFailureService do
  let(:error) { ArgumentError.new("x" * 2000) }

  it "records the error, truncated, against an asset that may not exist" do
    described_class.call("GONE", "stock", error)

    attempt = AssetSyncAttempt.find_by!(symbol: "GONE")
    expect(attempt).to be_status_failed
    expect(attempt.asset).to be_nil
    expect(attempt.category).to eq("stock")
    expect(attempt.error_class).to eq("ArgumentError")
    expect(attempt.error_message.length).to eq(1000)
  end

  it "tallies the run and emits no data-updated event" do
    asset = create(:stock, symbol: "OUTCM")
    run = create(:asset_sync_run, total_count: 1)

    described_class.call(asset.symbol, asset.category, error, run_id: run.id)

    expect(run.reload.failed_count).to eq(1)
    expect(OutboxEvent.where(aggregate_id: asset.id)).to be_empty
  end

  context "with an attempt row that cannot be written" do
    before { allow(AssetSyncAttempt).to receive(:create!).and_raise(ActiveRecord::StatementInvalid, "db blip") }

    it "does not raise" do
      expect { described_class.call("GONE", "stock", error) }.not_to raise_error
    end
  end
end
