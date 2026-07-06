# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::AdxDataBuilderService do
  let(:stock) { build_stubbed(:stock) }
  let(:asset_values) do
    (1..60).map do |i|
      build_stubbed(:stock_value, asset: stock, date: (61 - i).days.ago,
                                  close: 100.0 + i, open: 99.0 + i,
                                  high: 103.0 + i, low: 97.0 + i)
    end
  end

  describe ".call" do
    context "with a single period" do
      subject(:result) { described_class.call(asset_values: asset_values, periods: [14]) }

      it "returns 3 datasets (ADX, +DI, -DI)" do
        expect(result.length).to eq(3)
      end

      it "labels the datasets with the period" do
        labels = result.pluck(:label)
        expect(labels).to include(a_string_including("ADX 14"))
        expect(labels).to include(a_string_including("+DI 14"))
        expect(labels).to include(a_string_including("-DI 14"))
      end

      it "sets pointRadius to 0 on all datasets" do
        result.each { |ds| expect(ds[:pointRadius]).to eq(0) }
      end

      it "sets pane to adx on all datasets" do
        result.each { |ds| expect(ds[:pane]).to eq("adx") }
      end

      it "returns data arrays matching input length" do
        result.each { |ds| expect(ds[:data].length).to eq(asset_values.length) }
      end

      it "uses the ADX period color for the ADX dataset" do
        adx_ds = result.find { |ds| ds[:label].start_with?("ADX") }
        expect(adx_ds[:borderColor]).to eq(Indicators::AdxDataBuilderService::ADX_COLORS[14])
      end

      it "uses the fixed +DI color" do
        di_plus_ds = result.find { |ds| ds[:label].start_with?("+DI") }
        expect(di_plus_ds[:borderColor]).to eq(Indicators::AdxDataBuilderService::DI_PLUS_COLOR)
      end

      it "uses the fixed -DI color" do
        di_minus_ds = result.find { |ds| ds[:label].start_with?("-DI") }
        expect(di_minus_ds[:borderColor]).to eq(Indicators::AdxDataBuilderService::DI_MINUS_COLOR)
      end

      it "renders +DI and -DI as dashed lines" do
        di_datasets = result.reject { |ds| ds[:label].start_with?("ADX") }
        di_datasets.each { |ds| expect(ds[:borderDash]).to eq([4, 4]) }
      end

      it "renders ADX as a solid line" do
        adx_ds = result.find { |ds| ds[:label].start_with?("ADX") }
        expect(adx_ds[:borderDash]).to eq([])
      end
    end

    context "with multiple periods" do
      subject(:result) { described_class.call(asset_values: asset_values, periods: [14, 21, 28]) }

      it "returns 3 datasets per period (9 total)" do
        expect(result.length).to eq(9)
      end

      it "assigns distinct labels for all ADX datasets" do
        adx_labels = result.select { |ds| ds[:label].start_with?("ADX") }.pluck(:label)
        expect(adx_labels.uniq.length).to eq(3)
      end

      it "ADX datasets have distinct colors per period" do
        adx_colors = result.select { |ds| ds[:label].start_with?("ADX") }.pluck(:borderColor)
        expect(adx_colors.uniq.length).to eq(3)
      end

      it "+DI datasets all share the same fixed color across periods" do
        di_plus_colors = result.select { |ds| ds[:label].start_with?("+DI") }.pluck(:borderColor)
        expect(di_plus_colors.uniq.length).to eq(1)
      end

      it "-DI datasets all share the same fixed color across periods" do
        di_minus_colors = result.select { |ds| ds[:label].start_with?("-DI") }.pluck(:borderColor)
        expect(di_minus_colors.uniq.length).to eq(1)
      end
    end

    context "with empty periods" do
      it "returns an empty array" do
        result = described_class.call(asset_values: asset_values, periods: [])
        expect(result).to eq([])
      end
    end

    context "with warmup_values" do
      let(:warmup_values) do
        (1..56).map do |i|
          build_stubbed(:stock_value, asset: stock, date: (117 - i).days.ago,
                                      close: 50.0 + i, open: 49.0 + i,
                                      high: 53.0 + i, low: 47.0 + i)
        end
      end

      it "data arrays still match asset_values length" do
        result = described_class.call(asset_values: asset_values, periods: [14], warmup_values: warmup_values)
        result.each { |ds| expect(ds[:data].length).to eq(asset_values.length) }
      end
    end
  end
end
