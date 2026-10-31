# frozen_string_literal: true

require "rails_helper"

RSpec.describe SingleAssetImportJob, type: :job do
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

      it "broadcasts row update via Turbo Streams" do
        described_class.perform_now(symbol, name, category)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "asset_row_#{symbol}")
        )
      end

      it "broadcasts success toast via Turbo Streams" do
        described_class.perform_now(symbol, name, category)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        )
      end
    end

    context "when the sync raises a StandardError" do
      before { price_source.fail_with(symbol, StandardError.new("Import failed")) }

      it "broadcasts error toast" do
        expect { described_class.perform_now(symbol, name, category) }.to raise_error(StandardError)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        )
      end

      it "broadcasts asset actions reset" do
        expect { described_class.perform_now(symbol, name, category) }.to raise_error(StandardError)
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "asset_row_#{symbol}_actions")
        )
      end

      it "re-raises the error" do
        expect do
          described_class.perform_now(symbol, name, category)
        end.to raise_error(StandardError, "Import failed")
      end
    end

    context "when the sync keeps hitting a transient error" do
      include ActiveJob::TestHelper

      before { price_source.fail_with(symbol, PriceSources::FetchError.new("network blip")) }

      it "is retried up to the attempt limit" do
        expect { perform_enqueued_jobs { described_class.perform_later(symbol, name, category) } }
          .to raise_error(Minitest::UnexpectedError, /network blip/)
        expect(price_source.requests.size).to eq(AssetSyncJob::MAX_IMPORT_ATTEMPTS)
      end
    end

    context "when the source has no data for the symbol" do
      include ActiveJob::TestHelper

      before { perform_enqueued_jobs { described_class.perform_later(symbol, name, category) } }

      it "does not retry" do
        expect(price_source.requests.size).to eq(1)
      end

      it "leaves no asset behind" do
        expect(Asset.find_by(symbol: symbol)).to be_nil
      end

      it "records one failed attempt that gives the reason" do
        expect(AssetSyncAttempt.sole).to have_attributes(
          status: "failed", attempt_number: 1, error_message: "No data found for symbol: AAPL"
        )
      end

      it "broadcasts error toast" do
        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        )
      end

      it "resets the row's actions" do
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "asset_row_#{symbol}_actions")
        )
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
  end
end
