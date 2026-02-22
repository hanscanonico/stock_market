# frozen_string_literal: true

require "rails_helper"

RSpec.describe SingleAssetImportJob, type: :job do
  describe "#perform" do
    let(:symbol) { "AAPL" }
    let(:name) { "Apple Inc." }
    let(:category) { "stock" }
    let(:stock) { create(:stock, symbol: symbol, name: name) }
    let(:stock_update_service) { instance_double(AssetUpdateService) }

    before do
      allow(AssetUpdateService).to receive(:new).and_return(stock_update_service)
      allow(stock_update_service).to receive(:call)
      allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
      allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    end

    context "when stock does not exist" do
      it "creates a new asset record" do
        expect do
          described_class.perform_now(symbol, name, category)
        end.to change(Stock, :count).by(1)

        new_stock = Stock.find_by(symbol: symbol)
        expect(new_stock.name).to eq(name)
      end

      it "sets currency from NAMES constants" do
        described_class.perform_now(symbol, name, category)

        new_stock = Stock.find_by(symbol: symbol)
        expect(new_stock.currency).to eq("USD")
      end

      it "sets base_currency and quote_currency for forex pairs" do
        described_class.perform_now("EURUSD=X", "EUR/USD", "foreign_exchange")

        fx = ForeignExchange.find_by(symbol: "EURUSD=X")
        expect(fx.base_currency).to eq("EUR")
        expect(fx.quote_currency).to eq("USD")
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

    it "calls AssetUpdateService" do
      described_class.perform_now(symbol, name, category)
      expect(AssetUpdateService).to have_received(:new)
      expect(stock_update_service).to have_received(:call)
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

    context "when an error occurs" do
      before do
        allow(stock_update_service).to receive(:call).and_raise(StandardError, "Import failed")
      end

      it "broadcasts error toast and button reset via Turbo Streams" do
        expect do
          described_class.perform_now(symbol, name, category)
        end.to raise_error(StandardError)

        expect(Turbo::StreamsChannel).to have_received(:broadcast_append_to).with(
          "assets",
          hash_including(target: "toast_container")
        )
        expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to).with(
          "assets",
          hash_including(target: "asset_row_#{symbol}_actions")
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
        it "deletes the asset record on failure" do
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

          expect(Rails.logger).to have_received(:info).with(/Cleaning up newly created asset record/)
        end
      end

      context "when stock already existed" do
        before do
          # Create the stock before the job runs
          Stock.create!(symbol: symbol, name: "Existing Name")
        end

        it "does not delete the asset record on failure" do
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
