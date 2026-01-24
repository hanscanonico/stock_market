# frozen_string_literal: true

require "rails_helper"

RSpec.describe DailyStockUpdateJob, type: :job do
  describe "#perform" do
    let!(:stock1) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
    let!(:stock2) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }
    let!(:stock3) { create(:stock, symbol: "GOOGL", name: "Alphabet Inc.") }

    it "updates all stocks using StockUpdateService" do
      # Allow any stock to receive new and return a mock service
      service_mock = double(call: true)
      allow(StockUpdateService).to receive(:new).and_return(service_mock)

      DailyStockUpdateJob.perform_now

      # Verify service was called for each stock
      expect(StockUpdateService).to have_received(:new).exactly(3).times
    end

    it "sets last_synced_at timestamp after successful update" do
      service_mock = double(call: true)
      allow(StockUpdateService).to receive(:new).and_return(service_mock)

      current_time = Time.current
      allow(Time).to receive(:current).and_return(current_time)

      DailyStockUpdateJob.perform_now

      [stock1, stock2, stock3].each do |stock|
        expect(stock.reload.last_synced_at).to be_within(1.second).of(current_time)
      end
    end

    it "does not set last_synced_at if update fails" do
      call_count = 0
      allow(StockUpdateService).to receive(:new) do
        call_count += 1
        service = double
        # First stock fails
        if call_count == 1
          allow(service).to receive(:call).and_raise(StandardError.new("Service failed"))
        else
          allow(service).to receive(:call).and_return(true)
        end
        service
      end

      DailyStockUpdateJob.perform_now

      # First stock should not have last_synced_at set
      expect(stock1.reload.last_synced_at).to be_nil
      # Others should
      expect(stock2.reload.last_synced_at).not_to be_nil
      expect(stock3.reload.last_synced_at).not_to be_nil
    end

    it "processes stocks in batches using find_each" do
      # Verify that find_each is being used (not all.each)
      expect(Stock).to receive(:find_each).and_call_original

      service_mock = double(call: true)
      allow(StockUpdateService).to receive(:new).and_return(service_mock)

      DailyStockUpdateJob.perform_now
    end

    it "continues processing even if one stock fails" do
      call_count = 0
      allow(StockUpdateService).to receive(:new) do
        call_count += 1
        service = double
        if call_count == 1
          allow(service).to receive(:call).and_raise(StandardError.new("Service failed"))
        else
          allow(service).to receive(:call).and_return(true)
        end
        service
      end

      expect { DailyStockUpdateJob.perform_now }.not_to raise_error
      expect(call_count).to eq(3) # All stocks should still be processed
    end

    it "handles empty stock list" do
      Stock.destroy_all

      expect(StockUpdateService).not_to receive(:new)

      DailyStockUpdateJob.perform_now
    end

    it "handles database errors gracefully" do
      allow(Stock).to receive(:count).and_raise(StandardError.new("Database error"))

      expect do
        DailyStockUpdateJob.perform_now
      end.to raise_error(StandardError)
    end

    it "queues the job correctly" do
      expect do
        DailyStockUpdateJob.perform_later
      end.to have_enqueued_job(DailyStockUpdateJob)
    end

    it "logs the correct count of updated stocks" do
      service_mock = double(call: true)
      allow(StockUpdateService).to receive(:new).and_return(service_mock)

      expect(Rails.logger).to receive(:info).with(/Found 3 stocks to update/)
      expect(Rails.logger).to receive(:info).with(%r{completed for 3/3 stocks})

      allow(Rails.logger).to receive(:info) # Allow other info logs

      DailyStockUpdateJob.perform_now
    end

    it "broadcasts row update via Turbo Streams for each successfully updated stock" do
      service_mock = double(call: true)
      allow(StockUpdateService).to receive(:new).and_return(service_mock)

      expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
        "stocks",
        hash_including(target: "stock_row_#{stock1.symbol}")
      ).at_least(:once)

      expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
        "stocks",
        hash_including(target: "stock_row_#{stock2.symbol}")
      ).at_least(:once)

      expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
        "stocks",
        hash_including(target: "stock_row_#{stock3.symbol}")
      ).at_least(:once)

      # Allow other broadcasts (toast, button reset)
      allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)

      DailyStockUpdateJob.perform_now
    end

    it "broadcasts completion toast and button reset via Turbo Streams" do
      service_mock = double(call: true)
      allow(StockUpdateService).to receive(:new).and_return(service_mock)

      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)

      # Expect toast broadcast
      expect(Turbo::StreamsChannel).to receive(:broadcast_append_to).with(
        "stocks",
        hash_including(target: "toast_container")
      ).at_least(:once)

      # Expect button reset
      expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
        "stocks",
        hash_including(target: "bulk_sync_button")
      ).at_least(:once)

      DailyStockUpdateJob.perform_now
    end

    it "broadcasts error toast on failure" do
      allow(Stock).to receive(:count).and_raise(StandardError.new("Database error"))

      expect(Turbo::StreamsChannel).to receive(:broadcast_append_to).with(
        "stocks",
        hash_including(target: "toast_container")
      )

      # Allow button reset
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)

      expect do
        DailyStockUpdateJob.perform_now
      end.to raise_error(StandardError)
    end

    it "does not broadcast row update for failed stocks" do
      call_count = 0
      allow(StockUpdateService).to receive(:new) do
        call_count += 1
        service = double
        if call_count == 1
          allow(service).to receive(:call).and_raise(StandardError.new("Service failed"))
        else
          allow(service).to receive(:call).and_return(true)
        end
        service
      end

      # Allow other broadcasts
      allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)

      # Should only broadcast row updates for successful updates (2 stocks)
      expect(Turbo::StreamsChannel).to receive(:broadcast_replace_to).with(
        "stocks",
        hash_including(target: /stock_row_/)
      ).exactly(2).times

      DailyStockUpdateJob.perform_now
    end
  end
end
