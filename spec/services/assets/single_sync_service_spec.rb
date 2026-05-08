# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::SingleSyncService, type: :service do
  describe ".call" do
    let(:symbol) { "AAPL" }
    let(:name) { "Apple Inc." }
    let(:category) { "stock" }

    context "when sync succeeds" do
      let(:asset) { create(:stock, symbol: symbol, name: name) }

      before do
        allow(Assets::AssetResolverService).to receive(:call).and_return({ asset: asset, newly_created: false })
        allow(Assets::UpdateService).to receive(:call)
      end

      it "returns the asset" do
        result = described_class.call(symbol: symbol, name: name, category: category)
        expect(result).to eq(asset)
      end

      it "calls Assets::UpdateService with the asset" do
        described_class.call(symbol: symbol, name: name, category: category)
        expect(Assets::UpdateService).to have_received(:call).with(asset)
      end

      it "updates last_synced_at" do
        described_class.call(symbol: symbol, name: name, category: category)
        expect(asset.reload.last_synced_at).to be_within(2.seconds).of(Time.current)
      end
    end

    context "when sync fails with a newly created asset" do
      before do
        allow(Assets::AssetResolverService).to receive(:call) do |symbol:, name:, **|
          built_asset = create(:stock, symbol: symbol, name: name)
          { asset: built_asset, newly_created: true }
        end
        allow(Assets::UpdateService).to receive(:call).and_raise(StandardError, "Download failed")
      end

      it "destroys the newly created record" do
        expect do
          described_class.call(symbol: symbol, name: name, category: category)
        rescue StandardError
          nil
        end.not_to change(Assets::Stock, :count)
      end

      it "re-raises the error" do
        expect do
          described_class.call(symbol: symbol, name: name, category: category)
        end.to raise_error(StandardError, "Download failed")
      end
    end

    context "when sync fails with an existing asset" do
      let!(:existing_stock) { create(:stock, symbol: symbol, name: name) }

      before do
        allow(Assets::AssetResolverService).to receive(:call).and_return({ asset: existing_stock, newly_created: false })
        allow(Assets::UpdateService).to receive(:call).and_raise(StandardError, "Download failed")
      end

      it "does not destroy the existing record" do
        expect do
          described_class.call(symbol: symbol, name: name, category: category)
        rescue StandardError
          nil
        end.not_to change(Assets::Stock, :count)
        expect(Assets::Stock.exists?(id: existing_stock.id)).to be true
      end

      it "re-raises the error" do
        expect do
          described_class.call(symbol: symbol, name: name, category: category)
        end.to raise_error(StandardError, "Download failed")
      end
    end
  end
end
