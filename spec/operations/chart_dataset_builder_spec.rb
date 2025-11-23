# frozen_string_literal: true

require "rails_helper"

RSpec.describe ChartDatasetBuilder do
  describe ".build" do
    let(:label) { "Test Stock" }
    let(:data) { [100.0, 110.0, 120.0] }

    context "when type is :main" do
      it "builds a dataset with main stock colors" do
        result = described_class.build(label: label, data: data, type: :main)

        expect(result).to be_a(Hash)
        expect(result[:label]).to eq(label)
        expect(result[:data]).to eq(data)
        expect(result[:borderColor]).to eq("rgb(75, 192, 192)")
        expect(result[:backgroundColor]).to eq("rgba(75, 192, 192, 0.2)")
        expect(result[:tension]).to eq(0.1)
        expect(result[:fill]).to be false
      end
    end

    context "when type is :comparison" do
      it "builds a dataset with comparison stock colors" do
        result = described_class.build(label: label, data: data, type: :comparison)

        expect(result).to be_a(Hash)
        expect(result[:label]).to eq(label)
        expect(result[:data]).to eq(data)
        expect(result[:borderColor]).to eq("rgb(255, 99, 132)")
        expect(result[:backgroundColor]).to eq("rgba(255, 99, 132, 0.2)")
        expect(result[:tension]).to eq(0.1)
        expect(result[:fill]).to be false
      end
    end

    context "when type is not specified" do
      it "defaults to :main type" do
        result = described_class.build(label: label, data: data)

        expect(result[:borderColor]).to eq("rgb(75, 192, 192)")
        expect(result[:backgroundColor]).to eq("rgba(75, 192, 192, 0.2)")
      end
    end

    context "when data is empty" do
      it "builds a dataset with empty data array" do
        result = described_class.build(label: label, data: [], type: :main)

        expect(result[:data]).to eq([])
        expect(result[:label]).to eq(label)
      end
    end

    context "when data contains nil values" do
      it "builds a dataset with nil values preserved" do
        data_with_nils = [100.0, nil, 120.0]
        result = described_class.build(label: label, data: data_with_nils, type: :main)

        expect(result[:data]).to eq(data_with_nils)
      end
    end

    context "with different label formats" do
      it "accepts any string label" do
        result = described_class.build(label: "AAPL - Apple Inc.", data: data, type: :main)

        expect(result[:label]).to eq("AAPL - Apple Inc.")
      end
    end
  end

  describe ".dataset_colors" do
    context "when type is :main" do
      it "returns main stock colors" do
        result = described_class.dataset_colors(:main)

        expect(result).to eq(
          border: "rgb(75, 192, 192)",
          background: "rgba(75, 192, 192, 0.2)"
        )
      end
    end

    context "when type is :comparison" do
      it "returns comparison stock colors" do
        result = described_class.dataset_colors(:comparison)

        expect(result).to eq(
          border: "rgb(255, 99, 132)",
          background: "rgba(255, 99, 132, 0.2)"
        )
      end
    end

    context "when type is unknown" do
      it "defaults to main stock colors" do
        result = described_class.dataset_colors(:unknown)

        expect(result).to eq(
          border: "rgb(75, 192, 192)",
          background: "rgba(75, 192, 192, 0.2)"
        )
      end
    end

    context "when type is nil" do
      it "defaults to main stock colors" do
        result = described_class.dataset_colors(nil)

        expect(result).to eq(
          border: "rgb(75, 192, 192)",
          background: "rgba(75, 192, 192, 0.2)"
        )
      end
    end
  end
end
