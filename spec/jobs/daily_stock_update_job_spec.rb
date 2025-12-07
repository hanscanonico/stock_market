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
  end
end
