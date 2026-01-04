# frozen_string_literal: true

require "rails_helper"

RSpec.describe SingleStockImportJob, type: :job do
  describe "#perform" do
    let(:symbol) { "AAPL" }
    let(:name) { "Apple Inc." }
    let(:category) { "stock" }
    let(:stock) { create(:stock, symbol: symbol, name: name, category: category) }
    let(:stock_update_service) { instance_double(StockUpdateService) }

    before do
      allow(StockUpdateService).to receive(:new).and_return(stock_update_service)
      allow(stock_update_service).to receive(:call)
      allow(ActionCable.server).to receive(:broadcast)
    end

    context "when stock does not exist" do
      it "creates a new stock record" do
        expect do
          described_class.perform_now(symbol, name, category)
        end.to change(Stock, :count).by(1)

        new_stock = Stock.find_by(symbol: symbol)
        expect(new_stock.name).to eq(name)
        expect(new_stock.category).to eq(category)
      end
    end

    context "when stock already exists" do
      before { stock }

      it "does not create a duplicate stock" do
        expect do
          described_class.perform_now(symbol, name, category)
        end.not_to change(Stock, :count)
      end

      it "updates the existing stock" do
        described_class.perform_now(symbol, name, category)
        expect(stock.reload.last_synced_at).to be_present
      end
    end

    it "calls StockUpdateService" do
      described_class.perform_now(symbol, name, category)
      expect(StockUpdateService).to have_received(:new)
      expect(stock_update_service).to have_received(:call)
    end

    it "broadcasts job_started event" do
      described_class.perform_now(symbol, name, category)
      expect(ActionCable.server).to have_received(:broadcast).with("sync", hash_including(event: "job_started", symbol: symbol))
    end

    it "broadcasts stock_updated event" do
      described_class.perform_now(symbol, name, category)
      expect(ActionCable.server).to have_received(:broadcast).with("sync", hash_including(event: "stock_updated", symbol: symbol))
    end

    it "broadcasts job_completed event" do
      described_class.perform_now(symbol, name, category)
      expect(ActionCable.server).to have_received(:broadcast).with("sync", hash_including(event: "job_completed", symbol: symbol, success: true))
    end

    context "when an error occurs" do
      before do
        allow(stock_update_service).to receive(:call).and_raise(StandardError, "Import failed")
      end

      it "broadcasts job_failed event" do
        expect do
          described_class.perform_now(symbol, name, category)
        end.to raise_error(StandardError)

        expect(ActionCable.server).to have_received(:broadcast).with("sync", hash_including(event: "job_failed", symbol: symbol))
      end

      it "logs the error" do
        allow(Rails.logger).to receive(:error)

        expect do
          described_class.perform_now(symbol, name, category)
        end.to raise_error(StandardError)

        expect(Rails.logger).to have_received(:error).with(/Failed to import/)
      end

      context "when stock was newly created" do
        it "deletes the stock record on failure" do
          expect do
            expect do
              described_class.perform_now(symbol, name, category)
            end.to raise_error(StandardError)
          end.not_to change(Stock, :count)
        end

        it "logs the cleanup action" do
          allow(Rails.logger).to receive(:info)
          allow(Rails.logger).to receive(:error)

          expect do
            described_class.perform_now(symbol, name, category)
          end.to raise_error(StandardError)

          expect(Rails.logger).to have_received(:info).with(/Cleaning up newly created stock record/)
        end
      end

      context "when stock already existed" do
        before do
          # Create the stock before the job runs
          Stock.create!(symbol: symbol, name: "Existing Name", category: "stock")
        end

        it "does not delete the stock record on failure" do
          expect do
            expect do
              described_class.perform_now(symbol, name, category)
            end.to raise_error(StandardError)
          end.not_to change(Stock, :count)

          expect(Stock.exists?(symbol: symbol)).to be true
        end
      end
    end
  end
end
