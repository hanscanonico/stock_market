# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::DestroyService do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  describe ".call" do
    context "when stock has associated stock_values" do
      let!(:asset_values) { create_list(:stock_value, 3, asset: stock) }

      it "destroys the stock" do
        expect do
          described_class.call(stock)
        end.to change(Assets::Stock, :count).by(-1)
      end

      it "destroys associated stock_values through dependent: :destroy" do
        expect do
          described_class.call(stock)
        end.to change(Assets::Value, :count).by(-3)
      end

      it "returns true on success" do
        result = described_class.call(stock)
        expect(result).to be true
      end
    end

    context "when stock has no associated stock_values" do
      let!(:stock_without_values) { create(:stock, symbol: "GOOGL", name: "Google Inc.") }

      it "destroys the stock" do
        expect do
          described_class.call(stock_without_values)
        end.to change(Assets::Stock, :count).by(-1)
      end

      it "returns true on success" do
        result = described_class.call(stock_without_values)
        expect(result).to be true
      end
    end

    context "when destruction fails" do
      before do
        # Simulate a before_destroy callback that prevents destruction
        allow(stock).to receive(:destroy!).and_raise(ActiveRecord::RecordNotDestroyed)
      end

      it "returns false" do
        result = described_class.call(stock)
        expect(result).to be false
      end

      it "does not destroy the stock" do
        expect do
          described_class.call(stock)
        end.not_to change(Assets::Stock, :count)
      end
    end
  end
end
