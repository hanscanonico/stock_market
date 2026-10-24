# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetDescriptionBatch do
  it "requires an Anthropic batch id" do
    expect(build(:asset_description_batch, anthropic_batch_id: nil)).not_to be_valid
  end

  it "requires a unique Anthropic batch id" do
    create(:asset_description_batch, anthropic_batch_id: "msgbatch_dup")
    expect(build(:asset_description_batch, anthropic_batch_id: "msgbatch_dup")).not_to be_valid
  end

  it "defaults its counts to zero" do
    batch = create(:asset_description_batch)
    expect([batch.succeeded_count, batch.failed_count]).to eq([0, 0])
  end

  describe ".unimported" do
    it "returns only batches without an import timestamp" do
      pending = create(:asset_description_batch)
      create(:asset_description_batch, imported_at: Time.current)
      expect(described_class.unimported).to contain_exactly(pending)
    end
  end
end
