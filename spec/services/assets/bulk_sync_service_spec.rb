# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::BulkSyncService, type: :service do
  describe ".call" do
    let(:yielded_results) { [] }
    let(:capture_block) { ->(result) { yielded_results << result } }

    context "with only_synced: true" do
      let!(:synced_stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", last_synced_at: 1.day.ago) }
      let!(:unsynced_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }

      before { price_source.add_rows("AAPL", [price_row(Date.new(2024, 1, 2))]) }

      it "only processes assets that have last_synced_at set" do
        described_class.call(category: nil, only_synced: true, &capture_block)
        expect(yielded_results.pluck(:symbol)).to include("AAPL")
        expect(yielded_results.pluck(:symbol)).not_to include("MSFT")
      end

      it "fetches prices for each synced asset" do
        described_class.call(category: nil, only_synced: true, &capture_block)
        expect(price_source.requests.pluck(:symbol)).to eq(["AAPL"])
      end

      it "updates last_synced_at on success" do
        described_class.call(category: nil, only_synced: true, &capture_block)
        expect(synced_stock.reload.last_synced_at).to be_within(2.seconds).of(Time.current)
      end

      it "yields success result per item" do
        described_class.call(category: nil, only_synced: true, &capture_block)
        expect(yielded_results.first).to include(success: true, error: nil, asset: synced_stock)
      end

      it "returns correct counts" do
        result = described_class.call(category: nil, only_synced: true, &capture_block)
        expect(result[:total_count]).to eq(1)
        expect(result[:updated_count]).to eq(1)
      end

      context "with a category filter" do
        before { create(:crypto, symbol: "BTC-USD", name: "Bitcoin", last_synced_at: 1.day.ago) }

        it "only processes assets of that category" do
          described_class.call(category: "stock", only_synced: true, &capture_block)
          expect(yielded_results.pluck(:symbol)).to include("AAPL")
          expect(yielded_results.pluck(:symbol)).not_to include("BTC-USD")
        end
      end
    end

    context "with only_synced: false" do
      let(:defined_symbols) do
        [
          { symbol: "AAPL", name: "Apple Inc.", category: "stock", currency: "USD" },
          { symbol: "MSFT", name: "Microsoft Corp.", category: "stock", currency: "USD" }
        ]
      end

      before do
        allow(Asset).to receive(:all_defined_symbols).and_return(defined_symbols)
        defined_symbols.each { |item| price_source.add_rows(item[:symbol], [price_row(Date.new(2024, 1, 2))]) }
      end

      it "uses Asset.all_defined_symbols" do
        described_class.call(category: nil, only_synced: false, &capture_block)
        expect(Asset).to have_received(:all_defined_symbols)
      end

      it "fetches prices for each item" do
        described_class.call(category: nil, only_synced: false, &capture_block)
        expect(price_source.requests.size).to eq(2)
      end

      it "updates last_synced_at on success" do
        described_class.call(category: nil, only_synced: false, &capture_block)
        yielded_results.each do |result|
          expect(result[:asset].reload.last_synced_at).to be_within(2.seconds).of(Time.current)
        end
      end

      it "yields success results for all items" do
        described_class.call(category: nil, only_synced: false, &capture_block)
        expect(yielded_results.size).to eq(2)
        expect(yielded_results.all? { |r| r[:success] }).to be true
      end

      it "returns correct counts" do
        result = described_class.call(category: nil, only_synced: false, &capture_block)
        expect(result[:total_count]).to eq(2)
        expect(result[:updated_count]).to eq(2)
      end

      context "with a category filter" do
        let(:defined_symbols) do
          [
            { symbol: "AAPL", name: "Apple Inc.", category: "stock", currency: "USD" },
            { symbol: "BTC-USD", name: "Bitcoin", category: "crypto", currency: "USD" }
          ]
        end

        it "filters symbols by category" do
          described_class.call(category: "stock", only_synced: false, &capture_block)
          symbols = yielded_results.pluck(:symbol)
          expect(symbols).to include("AAPL")
          expect(symbols).not_to include("BTC-USD")
        end
      end

      context "when an item fails" do
        before { price_source.fail_with("AAPL", StandardError.new("Update failed")) }

        it "continues processing remaining items after one failure" do
          expect { described_class.call(category: nil, only_synced: false, &capture_block) }.not_to raise_error
          expect(yielded_results.size).to eq(2)
        end

        it "yields failure result for the failed item" do
          described_class.call(category: nil, only_synced: false, &capture_block)
          failed = yielded_results.find { |r| !r[:success] }
          expect(failed).not_to be_nil
          expect(failed[:error]).to be_a(StandardError)
        end

        it "does not update last_synced_at for the failed item" do
          described_class.call(category: nil, only_synced: false, &capture_block)
          failed = yielded_results.find { |r| !r[:success] }
          expect(failed[:asset]).to be_nil
        end

        it "returns correct updated_count" do
          result = described_class.call(category: nil, only_synced: false, &capture_block)
          expect(result[:updated_count]).to eq(1)
          expect(result[:total_count]).to eq(2)
        end

        it "destroys the newly created asset on failure" do
          expect do
            described_class.call(category: nil, only_synced: false, &capture_block)
          end.to change(Assets::Stock, :count).by(1)
        end
      end

      context "when an existing asset fails" do
        let!(:existing) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

        before { price_source.fail_with("AAPL", StandardError.new("Failed")) }

        it "does not destroy the existing asset" do
          described_class.call(category: nil, only_synced: false, &capture_block)
          expect(Asset.exists?(id: existing.id)).to be true
        end
      end
    end
  end
end
