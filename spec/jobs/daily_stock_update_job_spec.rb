# frozen_string_literal: true

require "rails_helper"

RSpec.describe DailyStockUpdateJob, type: :job do
  describe "#perform" do
    let!(:stock1) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
    let!(:stock2) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }
    let!(:stock3) { create(:stock, symbol: "GOOGL", name: "Alphabet Inc.") }

    it "updates all stocks using StockUpdateService" do
      expect(StockUpdateService).to receive(:new).with(stock1).and_return(double(call: true))
      expect(StockUpdateService).to receive(:new).with(stock2).and_return(double(call: true))
      expect(StockUpdateService).to receive(:new).with(stock3).and_return(double(call: true))

      DailyStockUpdateJob.perform_now
    end

    it "continues processing even if one stock fails" do
      service1 = double
      service2 = double
      service3 = double

      allow(StockUpdateService).to receive(:new).with(stock1).and_return(service1)
      allow(StockUpdateService).to receive(:new).with(stock2).and_return(service2)
      allow(StockUpdateService).to receive(:new).with(stock3).and_return(service3)

      allow(service1).to receive(:call).and_raise(StandardError.new("Service failed"))
      allow(service2).to receive(:call).and_return(true)
      allow(service3).to receive(:call).and_return(true)

      expect { DailyStockUpdateJob.perform_now }.not_to raise_error
    end

    it "handles empty stock list" do
      Stock.destroy_all

      expect(StockUpdateService).not_to receive(:new)

      DailyStockUpdateJob.perform_now
    end

    it "handles database errors gracefully" do
      allow(Stock).to receive(:all).and_raise(StandardError.new("Database error"))

      expect do
        DailyStockUpdateJob.perform_now
      end.to raise_error(StandardError)
    end

    it "queues the job correctly" do
      expect do
        DailyStockUpdateJob.perform_later
      end.to have_enqueued_job(DailyStockUpdateJob)
    end
  end
end
