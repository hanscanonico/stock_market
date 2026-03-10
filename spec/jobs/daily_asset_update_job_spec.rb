# frozen_string_literal: true

require "rails_helper"

RSpec.describe DailyAssetUpdateJob, type: :job do
  it "retries at most 2 times" do
    expect(described_class.sidekiq_options_hash["retry"]).to eq(2)
  end

  describe "#perform" do
    let(:category) { nil }
    let(:only_synced) { false }

    before do
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
      allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    end

    it "queues the job correctly" do
      expect do
        described_class.perform_later
      end.to have_enqueued_job(described_class)
    end

    context "when BulkSync succeeds" do
      let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

      before do
        allow(Assets::BulkSync).to receive(:call)
          .and_yield({ asset: stock, symbol: "AAPL", name: "Apple Inc.", category: "stock", success: true, error: nil })
          .and_return({ updated_count: 1, total_count: 1 })
      end

      it "delegates to Assets::BulkSync with correct arguments" do
        described_class.perform_now("en", category, only_synced)
        expect(Assets::BulkSync).to have_received(:call).with(category: nil, only_synced: false)
      end

      it "broadcasts a row update for each yielded item" do
        described_class.perform_now("en", category, only_synced)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "asset_row_AAPL")
        )
      end

      it "broadcasts completion toast" do
        described_class.perform_now("en", category, only_synced)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        )
      end

      context "when only_synced is false" do
        it "broadcasts bulk_sync_button reset" do
          described_class.perform_now("en", category, only_synced)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
            "assets",
            hash_including(target: "bulk_sync_button")
          )
        end
      end

      context "with only_synced: true" do
        let(:only_synced) { true }

        before do
          allow(Assets::BulkSync).to receive(:call)
            .and_return({ updated_count: 0, total_count: 0 })
        end

        it "broadcasts bulk_update_synced_button reset" do
          described_class.perform_now("en", category, only_synced)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
            "assets",
            hash_including(target: "bulk_update_synced_button")
          )
        end
      end
    end

    context "when BulkSync yields a failed item (no persisted asset)" do
      before do
        allow(Assets::BulkSync).to receive(:call)
          .and_yield({ asset: nil, symbol: "AAPL", name: "Apple Inc.", category: "stock", success: false,
                       error: StandardError.new("Failed") })
          .and_return({ updated_count: 0, total_count: 1 })
      end

      it "broadcasts the row with synced: false fallback data" do
        described_class.perform_now("en", category, only_synced)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "asset_row_AAPL")
        )
      end
    end

    context "when BulkSync raises a StandardError" do
      before do
        allow(Assets::BulkSync).to receive(:call).and_raise(StandardError, "Catastrophic failure")
      end

      it "broadcasts an error toast" do
        expect { described_class.perform_now("en", category, only_synced) }.to raise_error(StandardError)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        )
      end

      it "broadcasts button reset on failure" do
        expect { described_class.perform_now("en", category, only_synced) }.to raise_error(StandardError)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "bulk_sync_button")
        )
      end

      it "re-raises the error" do
        expect do
          described_class.perform_now("en", category, only_synced)
        end.to raise_error(StandardError, "Catastrophic failure")
      end
    end
  end
end
