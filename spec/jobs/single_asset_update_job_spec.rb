# frozen_string_literal: true

require "rails_helper"

RSpec.describe SingleAssetUpdateJob, type: :job do
  describe "#perform" do
    let(:symbol) { "AAPL" }
    let(:name) { "Apple Inc." }
    let(:category) { "stock" }

    before do
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
      allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    end

    context "when the sync succeeds" do
      let(:asset) do
        create(:stock, symbol: symbol, name: name, last_synced_at: Time.current, asset_values_count: 100)
      end

      before do
        allow(Assets::SingleSyncService).to receive(:call).and_return(asset)
      end

      it "delegates to Assets::SingleSyncService with correct arguments" do
        described_class.perform_now(symbol, name, category)
        expect(Assets::SingleSyncService).to have_received(:call).with(symbol: symbol, name: name, category: category)
      end

      it "broadcasts the updated row" do
        described_class.perform_now(symbol, name, category)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "asset_row_#{symbol}")
        )
      end

      it "does not broadcast an error toast" do
        described_class.perform_now(symbol, name, category)
        expect(Turbo::StreamsChannel).not_to have_received(:broadcast_append_to)
      end

      it "records a succeeded attempt against its run and completes it" do
        run = create(:asset_sync_run, total_count: 1)
        described_class.perform_now(symbol, name, category, "en", run_id: run.id)
        attempt = AssetSyncAttempt.last
        expect(attempt).to be_status_succeeded
        expect(attempt.symbol).to eq(symbol)
        expect(run.reload).to be_status_completed
      end

      it "emits an asset-data-updated outbox event" do
        expect { described_class.perform_now(symbol, name, category) }
          .to change { OutboxEvent.where(event_type: OutboxEvent::ASSET_DATA_UPDATED).count }.by(1)
      end
    end

    context "when a transient import error occurs" do
      before do
        allow(Assets::SingleSyncService)
          .to receive(:call).and_raise(Assets::PythonScriptRunnerService::Error.new("network blip"))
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
        allow(job).to receive(:final_import_attempt?).and_return(true)
        job.perform_now
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets", hash_including(target: "toast_container")
        )
      end

      it "records a failed attempt against its run once retries are exhausted" do
        run = create(:asset_sync_run, total_count: 1)
        job = described_class.new(symbol, name, category, "en", run_id: run.id)
        allow(job).to receive(:final_import_attempt?).and_return(true)
        job.perform_now
        attempt = AssetSyncAttempt.last
        expect(attempt).to be_status_failed
        expect(attempt.error_class).to eq("Assets::PythonScriptRunnerService::Error")
        expect(run.reload.failed_count).to eq(1)
      end
    end

    describe "the script's exit outcome" do
      include ActiveJob::TestHelper

      let(:run) { create(:asset_sync_run, total_count: 1) }
      let(:script) { ["sh", "-c", "exit 1"] }
      let(:script_timeout) { 5 }

      before do
        allow(Assets::SingleSyncService).to receive(:call) do
          Assets::PythonScriptRunnerService.call(timeout: script_timeout, command: script)
        end
      end

      def perform_with_retries
        perform_enqueued_jobs { described_class.perform_later(symbol, name, category, "en", run_id: run.id) }
      rescue Minitest::UnexpectedError => e
        raise e.error
      end

      context "when the script reports no data" do
        let(:script) { ["sh", "-c", "echo 'No data found for symbol: AAPL' >&2; exit 3"] }

        it "runs only once" do
          perform_with_retries
          expect(Assets::SingleSyncService).to have_received(:call).once
        end

        it "records one failed attempt that gives the reason" do
          perform_with_retries
          expect(AssetSyncAttempt.sole).to have_attributes(
            status: "failed", attempt_number: 1, asset_sync_run_id: run.id,
            error_class: "Assets::PythonScriptRunnerService::NoDataError",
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
      end

      context "when the script exits with any other non-zero code" do
        let(:script) { ["sh", "-c", "exit 1"] }

        it_behaves_like "a transient failure"
      end

      context "when the script times out" do
        let(:script) { ["sleep", "30"] }
        let(:script_timeout) { 0.1 }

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
        allow(Assets::SingleSyncService)
          .to receive(:call).and_raise(Assets::PythonScriptRunnerService::Error.new("network blip"))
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
            .with(instance_of(Assets::PythonScriptRunnerService::Error), extra: hash_including(symbol: symbol)).once
        end
      end

      context "when the script reports no data" do
        before do
          allow(Assets::SingleSyncService)
            .to receive(:call).and_raise(Assets::PythonScriptRunnerService::NoDataError.new("no data"))
        end

        it "does not report to Sentry" do
          job.perform_now
          expect(Sentry).not_to have_received(:capture_exception)
        end
      end
    end

    describe "#final_import_attempt?" do
      let(:job) { described_class.new(symbol, name, category) }
      let(:transient) { Assets::PythonScriptRunnerService::Error.new("blip") }

      it "is false for a retryable error before the last attempt" do
        job.executions = 1
        expect(job.send(:final_import_attempt?, transient)).to be(false)
      end

      it "is true for a retryable error on the last attempt" do
        job.executions = AssetSyncJob::MAX_IMPORT_ATTEMPTS
        expect(job.send(:final_import_attempt?, transient)).to be(true)
      end

      it "is true for a non-retryable error on the first attempt" do
        job.executions = 1
        expect(job.send(:final_import_attempt?, StandardError.new("bad symbol"))).to be(true)
      end
    end

    context "when the sync fails" do
      let(:error) { StandardError.new("Network timeout") }

      before do
        allow(Assets::SingleSyncService).to receive(:call).and_raise(error)
      end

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
        before do
          allow(Asset).to receive(:find_by_symbol).with(symbol).and_return(nil)
        end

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
