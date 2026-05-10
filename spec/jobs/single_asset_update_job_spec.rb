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
          allow(Assets::Base).to receive(:find_by_symbol).with(symbol).and_return(nil)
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
