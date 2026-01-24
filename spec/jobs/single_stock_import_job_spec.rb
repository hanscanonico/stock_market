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
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
      allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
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

    it "broadcasts row update via Turbo Streams" do
      described_class.perform_now(symbol, name, category)
      expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
        "stocks",
        hash_including(target: "stock_row_#{symbol}")
      )
    end

    it "broadcasts success toast via Turbo Streams" do
      described_class.perform_now(symbol, name, category)
      expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
        "stocks",
        hash_including(target: "toast_container")
      )
    end

    context "when an error occurs" do
      before do
        allow(stock_update_service).to receive(:call).and_raise(StandardError, "Import failed")
      end

      it "broadcasts error toast and button reset via Turbo Streams" do
        expect do
          described_class.perform_now(symbol, name, category)
        end.to raise_error(StandardError)

        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "stocks",
          hash_including(target: "toast_container")
        )
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "stocks",
          hash_including(target: "stock_row_#{symbol}_actions")
        )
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
