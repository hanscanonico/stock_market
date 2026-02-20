# frozen_string_literal: true

require "rails_helper"

RSpec.describe DailyAssetUpdateJob, type: :job do
  describe "#perform" do
    it "queues the job correctly" do
      expect do
        DailyAssetUpdateJob.perform_later
      end.to have_enqueued_job(DailyAssetUpdateJob)
    end

    context "when no assets exist" do
      it "does not call AssetUpdateService" do
        expect(AssetUpdateService).not_to receive(:new)
        DailyAssetUpdateJob.perform_now
      end
    end

    context "when assets exist" do
      let!(:stock1) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
      let!(:stock2) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }
      let!(:stock3) { create(:stock, symbol: "GOOGL", name: "Alphabet Inc.") }

      let(:service_mock) { double(call: true) }

      before do
        allow(AssetUpdateService).to receive(:new).and_return(service_mock)
      end

      it "calls AssetUpdateService for each asset" do
        DailyAssetUpdateJob.perform_now
        expect(AssetUpdateService).to have_received(:new).exactly(3).times
      end

      it "sets last_synced_at timestamp after successful update" do
        current_time = Time.current
        allow(Time).to receive(:current).and_return(current_time)

        DailyAssetUpdateJob.perform_now

        [stock1, stock2, stock3].each do |stock|
          expect(stock.reload.last_synced_at).to be_within(1.second).of(current_time)
        end
      end

      it "does not set last_synced_at if update fails" do
        call_count = 0
        allow(AssetUpdateService).to receive(:new) do
          call_count += 1
          service = double
          if call_count == 1
            allow(service).to receive(:call).and_raise(StandardError.new("Service failed"))
          else
            allow(service).to receive(:call).and_return(true)
          end
          service
        end

        DailyAssetUpdateJob.perform_now

        expect(stock1.reload.last_synced_at).to be_nil
        expect(stock2.reload.last_synced_at).not_to be_nil
        expect(stock3.reload.last_synced_at).not_to be_nil
      end

      it "processes assets in batches using find_each" do
        expect(Stock).to receive(:find_each).and_call_original
        DailyAssetUpdateJob.perform_now
      end

      it "continues processing even if one asset fails" do
        call_count = 0
        allow(AssetUpdateService).to receive(:new) do
          call_count += 1
          service = double
          if call_count == 1
            allow(service).to receive(:call).and_raise(StandardError.new("Service failed"))
          else
            allow(service).to receive(:call).and_return(true)
          end
          service
        end

        expect { DailyAssetUpdateJob.perform_now }.not_to raise_error
        expect(call_count).to eq(3)
      end

      it "handles database errors gracefully" do
        allow(Stock).to receive(:count).and_raise(StandardError.new("Database error"))

        expect { DailyAssetUpdateJob.perform_now }.to raise_error(StandardError)
      end

      it "logs the correct count of updated assets" do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Found 3 assets to update/)
        expect(Rails.logger).to receive(:info).with(%r{completed for 3/3 assets})

        DailyAssetUpdateJob.perform_now
      end

      it "broadcasts a row update via Turbo Streams for each successfully updated asset" do
        allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
        allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)

        [stock1, stock2, stock3].each do |stock|
          expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
            "assets",
            hash_including(target: "asset_row_#{stock.symbol}")
          ).at_least(:once)
        end

        DailyAssetUpdateJob.perform_now
      end

      it "broadcasts completion toast and button reset via Turbo Streams" do
        allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)

        expect(Turbo::StreamsChannel).to receive(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        ).at_least(:once)

        expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "bulk_sync_button")
        ).at_least(:once)

        DailyAssetUpdateJob.perform_now
      end

      it "broadcasts error toast on failure" do
        allow(Stock).to receive(:count).and_raise(StandardError.new("Database error"))
        allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)

        expect(Turbo::StreamsChannel).to receive(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        )

        expect { DailyAssetUpdateJob.perform_now }.to raise_error(StandardError)
      end

      it "does not broadcast a row update for failed assets" do
        call_count = 0
        allow(AssetUpdateService).to receive(:new) do
          call_count += 1
          service = double
          if call_count == 1
            allow(service).to receive(:call).and_raise(StandardError.new("Service failed"))
          else
            allow(service).to receive(:call).and_return(true)
          end
          service
        end

        allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
        allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)

        expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
          "assets",
          hash_including(target: /asset_row_/)
        ).exactly(2).times

        DailyAssetUpdateJob.perform_now
      end
    end
  end
end
