# frozen_string_literal: true

require "rails_helper"

RSpec.describe Currencies::DisplayCurrencyResolverService do
  let(:stock) { create(:stock, currency: "USD") }
  let(:eur_fx) { create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD") }

  let(:start_date) { 3.days.ago.to_date }
  let(:end_date)   { 1.day.ago.to_date }

  before do
    [3, 2, 1].each do |n|
      create(:stock_value, asset: stock, date: n.days.ago.to_date, close: 100.0, open: 100.0, high: 101.0, low: 99.0)
      create(:stock_value, asset: eur_fx, date: n.days.ago.to_date, close: 1.1, open: 1.1, high: 1.11, low: 1.09)
    end
  end

  let(:asset_values) { stock.asset_values.by_date_range(start_date, end_date) }

  def call(**overrides)
    described_class.call(
      requested: "EUR", asset: stock, asset_values: asset_values, **overrides
    )
  end

  describe "#call" do
    context "without a comparison asset" do
      context "when the requested currency is available" do
        it "returns the requested currency as display_currency" do
          expect(call.display_currency).to eq("EUR")
        end
      end

      context "when the requested currency is unavailable" do
        it "falls back to the asset's native currency" do
          expect(call(requested: "GBP").display_currency).to eq("USD")
        end
      end

      context "when requested is blank" do
        it "falls back to the asset's native currency" do
          expect(call(requested: "").display_currency).to eq("USD")
        end
      end

      it "exposes available_currencies including source and covered targets" do
        expect(call.available_currencies).to include("USD", "EUR")
      end
    end

    context "with a comparison asset" do
      let(:comp_stock) { create(:stock, currency: "EUR") }

      before do
        [3, 2, 1].each do |n|
          create(:stock_value, asset: comp_stock, date: n.days.ago.to_date,
                               close: 50.0, open: 50.0, high: 51.0, low: 49.0)
        end
      end

      let(:comp_values) { comp_stock.asset_values.by_date_range(start_date, end_date) }

      context "when comparison_mode is true and requested is available" do
        it "returns the requested currency" do
          result = call(comparison_asset: comp_stock, comparison_values: comp_values, comparison_mode: true)
          expect(result.display_currency).to eq("EUR")
        end
      end

      context "when comparison_mode is false" do
        it "returns nil regardless of requested currency" do
          result = call(comparison_asset: comp_stock, comparison_values: comp_values, comparison_mode: false)
          expect(result.display_currency).to be_nil
        end
      end

      context "when comparison_mode is true but requested is unavailable" do
        it "returns nil" do
          result = call(requested: "GBP", comparison_asset: comp_stock, comparison_values: comp_values,
                        comparison_mode: true)
          expect(result.display_currency).to be_nil
        end
      end
    end

    it "returns available_currencies containing the source and covered targets" do
      result = call
      expect(result.available_currencies).to include("USD", "EUR")
    end
  end
end
