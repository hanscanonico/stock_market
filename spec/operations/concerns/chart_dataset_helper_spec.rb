# frozen_string_literal: true

require "rails_helper"

# Test class to include the concern
class TestChartDatasetHelper
  include ChartDatasetHelper
end

RSpec.describe ChartDatasetHelper do
  let(:test_class) { TestChartDatasetHelper.new }

  describe "#build_dataset" do
    let(:label) { "Test Dataset" }
    let(:data) { [100.0, 200.0, 300.0] }
    let(:border_color) { "rgb(75, 192, 192)" }

    it "builds a dataset with correct structure" do
      result = test_class.build_dataset(label: label, data: data, border_color: border_color)

      expect(result).to be_a(Hash)
      expect(result[:label]).to eq(label)
      expect(result[:data]).to eq(data)
      expect(result[:borderColor]).to eq(border_color)
      expect(result[:tension]).to eq(0.1)
      expect(result[:fill]).to be false
    end

    it "converts RGB border color to RGBA background color" do
      result = test_class.build_dataset(label: label, data: data, border_color: border_color)

      expect(result[:backgroundColor]).to eq("rgba(75, 192, 192, 0.2)")
    end

    context "with different RGB colors" do
      it "handles red color correctly" do
        result = test_class.build_dataset(
          label: label,
          data: data,
          border_color: "rgb(255, 99, 132)"
        )

        expect(result[:backgroundColor]).to eq("rgba(255, 99, 132, 0.2)")
      end

      it "handles green color correctly" do
        result = test_class.build_dataset(
          label: label,
          data: data,
          border_color: "rgb(46, 204, 113)"
        )

        expect(result[:backgroundColor]).to eq("rgba(46, 204, 113, 0.2)")
      end
    end

    context "with empty data" do
      it "builds dataset with empty array" do
        result = test_class.build_dataset(label: label, data: [], border_color: border_color)

        expect(result[:data]).to eq([])
        expect(result[:label]).to eq(label)
      end
    end

    context "with nil values in data" do
      it "preserves nil values" do
        data_with_nils = [100.0, nil, 300.0]
        result = test_class.build_dataset(label: label, data: data_with_nils, border_color: border_color)

        expect(result[:data]).to eq(data_with_nils)
      end
    end
  end
end
