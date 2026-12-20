# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetSyncJob do
  describe "#perform" do
    let(:symbol) { "AAPL" }
    let(:name) { "Apple Inc." }
    let(:category) { "stock" }

    before do
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
      allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    end

    context "when the sync succeeds" do
      before { price_source.add_rows(symbol, [price_row(Date.new(2024, 1, 2))]) }

      it "fetches the symbol's prices and stores them" do
        described_class.perform_now(symbol, name, category)
        expect(price_source.requests.pluck(:symbol)).to eq([symbol])
        expect(Asset.find_by!(symbol: symbol).asset_values_count).to eq(1)
      end

      it "fetches the full history it is asked for, though the asset has prices" do
        create(:stock_value, asset: create(:stock, symbol: symbol), date: Date.new(2024, 1, 2))

        described_class.perform_now(symbol, name, category, "en", history: :full)

        expect(price_source.requests).to eq([{ symbol: symbol, since: nil }])
      end

      it "broadcasts the updated row" do
        described_class.perform_now(symbol, name, category)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "asset_row_#{symbol}")
        )
      end

      it "shows no toast" do
        described_class.perform_now(symbol, name, category)
        expect(Turbo::StreamsChannel).not_to have_received(:broadcast_append_to)
      end

      context "with an admin asking to be told" do
        it "announces the import in a success toast" do
          described_class.perform_now(symbol, name, category, "en", announce: true)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
            "assets", hash_including(target: "toast_container", locals: hash_including(type: "success"))
          )
        end
      end

      it "records a succeeded attempt against its run and completes it" do
        run = create(:asset_sync_run, total_count: 1)
        described_class.perform_now(symbol, name, category, "en", run_id: run.id)
        attempt = AssetSyncAttempt.last
        expect(attempt).to be_status_succeeded
        expect(attempt).to have_attributes(symbol: symbol, price_source: "in_memory")
        expect(run.reload).to be_status_completed
      end

      it "emits an asset-data-updated outbox event" do
        expect { described_class.perform_now(symbol, name, category) }
          .to change { OutboxEvent.where(event_type: OutboxEvent::ASSET_DATA_UPDATED).count }.by(1)
      end
    end

    context "when a transient import error occurs" do
      before do
        price_source.fail_with(symbol, PriceSources::FetchError.new("network blip"))
      end

      it "reschedules a retry instead of failing" do
        expect do
          described_class.perform_now(symbol, name, category)
        end.to have_enqueued_job(described_class)
      end

      it "does not surface a failure to the operator on an intermediate attempt" do
        described_class.perform_now(symbol, name, category)
        expect(Turbo::StreamsChannel).not_to have_received(:broadcast_append_to)
      end

      it "surfaces the failure to the operator once retries are exhausted" do
        job = described_class.new(symbol, name, category)
        job.executions = AssetSyncJob::MAX_IMPORT_ATTEMPTS
        job.perform_now
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets", hash_including(target: "toast_container")
        )
      end

      it "records a failed attempt against its run once retries are exhausted" do
        run = create(:asset_sync_run, total_count: 1)
        job = described_class.new(symbol, name, category, "en", run_id: run.id)
        job.executions = AssetSyncJob::MAX_IMPORT_ATTEMPTS
        job.perform_now
        attempt = AssetSyncAttempt.last
        expect(attempt).to be_status_failed
        expect(attempt).to have_attributes(error_class: "PriceSources::FetchError", price_source: "in_memory")
        expect(run.reload.failed_count).to eq(1)
      end
    end

    describe "a fetch's outcome" do
      include ActiveJob::TestHelper

      let(:run) { create(:asset_sync_run, total_count: 1) }

      def perform_with_retries
        perform_enqueued_jobs { described_class.perform_later(symbol, name, category, "en", run_id: run.id) }
      rescue Minitest::UnexpectedError => e
        raise e.error
      end

      context "when the source has no data for the symbol" do
        it "runs only once" do
          perform_with_retries
          expect(price_source.requests.size).to eq(1)
        end

        it "records one failed attempt that gives the reason" do
          perform_with_retries
          expect(AssetSyncAttempt.sole).to have_attributes(
            status: "failed", attempt_number: 1, asset_sync_run_id: run.id,
            error_class: "PriceSources::NoDataError",
            error_message: "No data found for symbol: AAPL"
          )
        end

        it "folds the failure into its run" do
          perform_with_retries
          expect(run.reload).to have_attributes(failed_count: 1, status: "completed")
        end

        it "tells the operator why" do
          perform_with_retries
          expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
            "assets", hash_including(target: "toast_container")
          )
        end

        it "emits no asset-data-updated event" do
          perform_with_retries
          expect(OutboxEvent.where(event_type: OutboxEvent::ASSET_DATA_UPDATED)).to be_empty
        end

        it "leaves no asset behind" do
          perform_with_retries
          expect(Asset.find_by(symbol: symbol)).to be_nil
        end

        context "with an asset we already sync" do
          let(:synced_at) { Time.zone.local(2026, 1, 2, 3, 4, 5) }
          let!(:existing) { create(:stock, symbol: symbol, name: name, last_synced_at: synced_at) }

          it "leaves last_synced_at alone, so the asset shows as stale" do
            perform_with_retries
            expect(existing.reload.last_synced_at).to eq(synced_at)
          end
        end
      end

      context "when the fetch fails transiently" do
        before { price_source.fail_with(symbol, PriceSources::FetchError.new("connection refused")) }

        context "with a new asset, which fetches its full history" do
          it_behaves_like "a transient failure"

          it "asks for the full history" do
            expect { perform_with_retries }.to raise_error(PriceSources::FetchError)
            expect(price_source.requests.pluck(:since)).to all(be_nil)
          end
        end

        context "with an asset that has prices, which fetches incrementally" do
          let!(:existing) { create(:stock, symbol: symbol, name: name, last_synced_at: 1.day.ago) }

          before do
            create(:stock_value, asset: existing, date: Date.current - 1)
            Asset.reset_counters(existing.id, :asset_values)
          end

          it_behaves_like "a transient failure"

          it "asks for an incremental window" do
            expect { perform_with_retries }.to raise_error(PriceSources::FetchError)
            expect(price_source.requests.pluck(:since)).to all(be_a(Date))
          end
        end
      end

      context "when every row the source returns is unusable" do
        before { price_source.add_rows(symbol, [price_row(nil)]) }

        it "records a final failure, never a success" do
          perform_with_retries
          expect(AssetSyncAttempt.sole).to have_attributes(status: "failed", error_class: "PriceSources::NoDataError")
          expect(price_source.requests.size).to eq(1)
        end
      end

      context "when the source returns an empty result" do
        before { price_source.add_rows(symbol, []) }

        it_behaves_like "a transient failure"
      end
    end

    describe "Sentry reporting" do
      let(:job) { described_class.new(symbol, name, category) }

      before do
        # sentry-rails wraps perform_now in its ActiveJob integration, which calls into a real
        # client that isn't configured in test — stub it so only our app-level capture runs.
        allow(job).to receive(:already_supported_by_sentry_integration?).and_return(true)
        allow(Sentry).to receive(:initialized?).and_return(true)
        allow(Sentry).to receive(:capture_exception)
        price_source.fail_with(symbol, PriceSources::FetchError.new("network blip"))
      end

      context "on an intermediate retryable attempt" do
        it "does not report to Sentry" do
          job.executions = 1
          job.perform_now
          expect(Sentry).not_to have_received(:capture_exception)
        end
      end

      context "on the final attempt" do
        it "reports to Sentry exactly once" do
          job.executions = AssetSyncJob::MAX_IMPORT_ATTEMPTS
          job.perform_now
          expect(Sentry).to have_received(:capture_exception)
            .with(instance_of(PriceSources::FetchError), extra: hash_including(symbol: symbol)).once
        end
      end

      context "when the source has no data" do
        before { price_source.fail_with(symbol, PriceSources::NoDataError.new("no data")) }

        it "does not report to Sentry" do
          job.perform_now
          expect(Sentry).not_to have_received(:capture_exception)
        end
      end
    end

    context "when the sync fails" do
      let(:error) { StandardError.new("Network timeout") }

      before { price_source.fail_with(symbol, error) }

      it "re-raises the error" do
        expect do
          described_class.perform_now(symbol, name, category)
        end.to raise_error(StandardError, "Network timeout")
      end

      context "when the asset already exists in the database" do
        let!(:existing) do
          create(:stock, symbol: symbol, name: name, last_synced_at: 1.day.ago, asset_values_count: 500)
        end

        it "broadcasts the row with the existing asset's data, not blank data" do
          expect { described_class.perform_now(symbol, name, category) }.to raise_error(StandardError)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
            "assets",
            hash_including(
              target: "asset_row_#{symbol}",
              locals: hash_including(
                symbol_data: hash_including(synced: true, asset_id: existing.id, asset_values_count: 500)
              )
            )
          )
        end

        it "broadcasts an error toast" do
          expect { described_class.perform_now(symbol, name, category) }.to raise_error(StandardError)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
            "assets",
            hash_including(target: "toast_container")
          )
        end
      end

      context "when the asset does not exist in the database" do
        it "broadcasts the row as unsynced" do
          expect { described_class.perform_now(symbol, name, category) }.to raise_error(StandardError)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
            "assets",
            hash_including(
              target: "asset_row_#{symbol}",
              locals: hash_including(
                symbol_data: hash_including(synced: false, asset_id: nil)
              )
            )
          )
        end

        it "broadcasts an error toast" do
          expect { described_class.perform_now(symbol, name, category) }.to raise_error(StandardError)
          expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
            "assets",
            hash_including(target: "toast_container")
          )
        end
      end
    end
  end
end
