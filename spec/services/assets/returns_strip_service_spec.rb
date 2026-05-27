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
