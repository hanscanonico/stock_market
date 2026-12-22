# frozen_string_literal: true

require "rails_helper"

RSpec.describe DailyAssetUpdateJob do
  describe "#perform" do
    let(:category) { nil }
    let(:only_synced) { false }
    let(:symbol_data) do
      [{ symbol: "AAPL", name: "Apple Inc.", category: "stock" }]
    end

    before do
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
      allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
      allow(Asset).to receive(:all_defined_symbols).and_return(symbol_data)
    end

    it "queues the job correctly" do
      expect do
        described_class.perform_later
      end.to have_enqueued_job(described_class)
    end

    context "when enqueuing succeeds" do
      it "enqueues a AssetSyncJob per symbol" do
        expect do
          described_class.perform_now(locale: "en", category: category, only_synced: only_synced)
        end.to have_enqueued_job(AssetSyncJob).with("AAPL", "Apple Inc.", "stock", "en", run_id: kind_of(Integer), history: :reread)
      end

      context "with several symbols" do
        let(:symbol_data) do
          [{ symbol: "AAPL", name: "Apple Inc.", category: "stock" },
           { symbol: "MSFT", name: "Microsoft", category: "stock" }]
        end

        it "enqueues every AssetSyncJob in one bulk insert" do
          allow(ActiveJob).to receive(:perform_all_later).and_call_original

          described_class.perform_now(locale: "en")

          both_jobs = contain_exactly(an_instance_of(AssetSyncJob), an_instance_of(AssetSyncJob))
          expect(ActiveJob).to have_received(:perform_all_later).once.with(both_jobs)
        end
      end

      context "with a full history asked for" do
        it "asks every asset for its full history" do
          expect { described_class.perform_now(locale: "en", history: :full, source: "admin") }
            .to have_enqueued_job(AssetSyncJob)
            .with("AAPL", "Apple Inc.", "stock", "en", run_id: kind_of(Integer), history: :full)
        end
      end

      it "opens an AssetSyncRun sized to the batch" do
        expect { described_class.perform_now(locale: "en", category: category, only_synced: only_synced) }
          .to change(AssetSyncRun, :count).by(1)
        run = AssetSyncRun.last
        expect(run.total_count).to eq(symbol_data.size)
        expect(run.source).to eq("schedule")
      end

      context "when told so" do
        it "records an admin-sourced run" do
          described_class.perform_now(locale: "en", category: category, only_synced: only_synced, source: "admin")
          expect(AssetSyncRun.last.source).to eq("admin")
        end
      end

      it "broadcasts a queued toast" do
        described_class.perform_now(locale: "en", category: category, only_synced: only_synced)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        )
      end

      context "when only_synced is false" do
        it "broadcasts bulk_sync_button reset" do
          described_class.perform_now(locale: "en", category: category, only_synced: only_synced)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
            "assets",
            hash_including(target: "bulk_sync_button_all")
          )
        end
      end

      context "with only_synced: true" do
        let(:only_synced) { true }
        let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", last_synced_at: 1.day.ago) }

        it "broadcasts bulk_update_synced_button reset" do
          described_class.perform_now(locale: "en", category: category, only_synced: only_synced)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
            "assets",
            hash_including(target: "bulk_update_synced_button_all")
          )
        end

        it "enqueues a AssetSyncJob for each synced asset" do
          expect do
            described_class.perform_now(locale: "en", category: category, only_synced: only_synced)
          end.to have_enqueued_job(AssetSyncJob).with("AAPL", "Apple Inc.", "stock", "en", run_id: kind_of(Integer), history: :reread)
        end

        it "leaves out an asset that is no longer tracked" do
          create(:stock, symbol: "RETIRED", last_synced_at: 3.months.ago)

          described_class.perform_now(category: category, only_synced: only_synced)

          expect(enqueued_jobs.select { |job| job["job_class"] == "AssetSyncJob" }.map { |job| job["arguments"].first }).to eq(["AAPL"])
        end
      end

      context "with a category filter" do
        let(:category) { "stock" }

        before do
          allow(Asset).to receive(:all_defined_symbols).and_return(
            [
              { symbol: "AAPL", name: "Apple Inc.", category: "stock" },
              { symbol: "BTC-USD", name: "Bitcoin", category: "crypto" }
            ]
          )
        end

        it "only enqueues a job for the matching category" do
          expect do
            described_class.perform_now(locale: "en", category: category, only_synced: only_synced)
          end.to have_enqueued_job(AssetSyncJob).with("AAPL", "Apple Inc.", "stock", "en", run_id: kind_of(Integer), history: :reread)
                                                .exactly(1).times

          expect do
            described_class.perform_now(locale: "en", category: category, only_synced: only_synced)
          end.not_to have_enqueued_job(AssetSyncJob)
            .with("BTC-USD", "Bitcoin", "crypto", "en", run_id: kind_of(Integer), history: :reread)
        end
      end
    end

    context "when an error occurs during enqueueing" do
      before do
        allow(Asset).to receive(:all_defined_symbols).and_raise(StandardError, "DB unavailable")
      end

      it "re-raises the error" do
        expect do
          described_class.perform_now(locale: "en", category: category, only_synced: only_synced)
        end.to raise_error(StandardError, "DB unavailable")
      end

      it "resets the bulk_sync_button so it is not stuck disabled" do
        expect { described_class.perform_now(locale: "en", category: category, only_synced: only_synced) }.to raise_error(StandardError)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "bulk_sync_button_all")
        )
      end

      context "with only_synced: true" do
        let(:only_synced) { true }

        before do
          allow(Asset).to receive(:tracked).and_raise(StandardError, "DB unavailable")
        end

        it "resets the bulk_update_synced_button so it is not stuck disabled" do
          expect { described_class.perform_now(locale: "en", category: category, only_synced: only_synced) }.to raise_error(StandardError)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
            "assets",
            hash_including(target: "bulk_update_synced_button_all")
          )
        end
      end
    end
  end
end
