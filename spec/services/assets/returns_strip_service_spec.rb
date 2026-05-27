# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ReturnsStripService do
  let(:asset) { create(:stock, symbol: "AAPL") }
  let(:today) { Date.new(2026, 5, 26) }

  describe "#call" do
    context "when the asset has no values" do
      it "returns nil" do
        expect(described_class.call(asset: asset, today: today)).to be_nil
      end
    end

    context "with three years of synthetic history" do
      before do
        # Closes at 100 on 2023-01-01 ramping linearly to 200 on 2026-05-26.
        first_date = Date.new(2023, 1, 1)
        days = (today - first_date).to_i
        (0..days).each do |offset|
          date = first_date + offset
          close = 100.0 + (offset.to_f * 100.0 / days)
          create(:stock_value, asset: asset, date: date, close: close,
                               open: close, high: close, low: close, volume: 1)
        end
      end

      it "returns a cell for every WINDOW" do
        cells = described_class.call(asset: asset, today: today)
        labels = cells.map { |cell| cell.fetch(:label) }
        expect(labels).to eq(%w[1W 1M 3M YTD 1Y 3Y 5Y])
      end

      it "marks 1W/1M/3M/YTD/1Y/3Y available, 5Y unavailable" do
        cells = described_class.call(asset: asset, today: today).index_by { |c| c[:label] }
        %w[1W 1M 3M YTD 1Y 3Y].each { |label| expect(cells[label][:available]).to be true }
        expect(cells["5Y"][:available]).to be false
        expect(cells["5Y"][:value]).to be_nil
      end

      it "computes positive 1Y growth" do
        cells = described_class.call(asset: asset, today: today).index_by { |c| c[:label] }
        # Linear ramp 100→200 over ~1241 days; close 1Y ago is ~170.67, today 200.
        expect(cells["1Y"][:value]).to be_within(1.0).of(17.2)
      end
    end

    context "when target_currency differs from source_currency" do
      # EURUSD pair (base=EUR, quote=USD): rate = USD per 1 EUR.
      # ConverterService uses invert=true for this pair when converting USD→EUR (close / rate).
      # Rising EURUSD (EUR strengthens) means fewer EUR per USD → EUR-converted closes fall.
      let(:fx_pair) { create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD") }

      before do
        first_date = Date.new(2025, 1, 1)
        days = (today - first_date).to_i
        (0..days).each do |offset|
          date = first_date + offset
          close = 100.0
          create(:stock_value, asset: asset, date: date, close: close,
                               open: close, high: close, low: close, volume: 1)
          # EURUSD rises from 1.0 to 1.2: EUR strengthens, so USD-priced asset loses value in EUR
          fx_close = 1.0 + (offset.to_f * 0.2 / days)
          create(:stock_value, asset: fx_pair, date: date, close: fx_close,
                               open: fx_close, high: fx_close, low: fx_close, volume: 0)
        end
      end

      context "with matching source and target currency" do
        it "produces the same result as the default (no-currency-args) call" do
          explicit = described_class.call(asset: asset, source_currency: "USD", target_currency: "USD", today: today)
          default_call = described_class.call(asset: asset, today: today)
          expect(explicit.pluck(:value)).to eq(default_call.pluck(:value))
        end
      end

      context "with differing source and target currency" do
        it "computes percentages from converted closes" do
          native_cells = described_class.call(asset: asset, source_currency: "USD", target_currency: "USD", today: today)
          eur_cells = described_class.call(asset: asset, source_currency: "USD", target_currency: "EUR", today: today)

          native_1y = native_cells.find { |c| c[:label] == "1Y" }
          eur_1y = eur_cells.find { |c| c[:label] == "1Y" }

          # Native USD closes are flat (100), so native 1Y return is 0%.
          # EURUSD rises from 1.0→1.2; 1Y anchor factor ≈ 1/1.057, latest factor = 1/1.2
          # → EUR-converted closes fall → ~−11.9% return.
          expect(native_1y[:value]).to be_within(0.5).of(0.0)
          expect(eur_1y[:value]).to be_within(1.0).of(-11.9)
        end
      end
    end

    context "when only one value exists" do
      before do
        create(:stock_value, asset: asset, date: today, close: 100,
                             open: 100, high: 100, low: 100, volume: 1)
      end

      it "returns cells marked unavailable" do
        cells = described_class.call(asset: asset, today: today)
        expect(cells).to all(include(available: false))
      end
    end
  end
end
