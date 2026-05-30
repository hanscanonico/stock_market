# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::PeriodBuilderBaseService do
  let(:stock) { create(:stock) }
  let(:asset_values) do
    (1..10).map { |i| create(:stock_value, asset: stock, date: (11 - i).days.ago, close: i * 10.0) }
  end

  describe "abstract hook enforcement" do
    let(:incomplete_subclass) { Class.new(described_class) }

    context "with no hooks defined" do
      it "raises NotImplementedError for calculator_class" do
        instance = incomplete_subclass.new(asset_values: asset_values, periods: [20])
        expect { instance.call }.to raise_error(NotImplementedError, /calculator_class/)
      end
    end

    context "with calculator_class defined but colors missing" do
      let(:partial_subclass) do
        Class.new(described_class) do
          def calculator_class = Indicators::SmaCalculatorService
        end
      end

      it "raises NotImplementedError for colors" do
        instance = partial_subclass.new(asset_values: asset_values, periods: [20])
        expect { instance.call }.to raise_error(NotImplementedError, /colors/)
      end
    end

    context "with calculator_class and colors defined but label_prefix missing" do
      let(:partial_subclass) do
        Class.new(described_class) do
          def calculator_class = Indicators::SmaCalculatorService
          def colors           = { 20 => "rgb(1, 2, 3)" }
        end
      end

      it "raises NotImplementedError for label_prefix" do
        instance = partial_subclass.new(asset_values: asset_values, periods: [20])
        expect { instance.call }.to raise_error(NotImplementedError, /label_prefix/)
      end
    end
  end

  describe "data_key extraction" do
    let(:subclass_with_data_key) do
      Class.new(described_class) do
        def calculator_class = Indicators::AtrCalculatorService
        def colors           = { 14 => "rgb(1, 2, 3)" }
        def label_prefix     = "TEST"
        def pane             = "test"
        def data_key         = :value
      end
    end

    let(:asset_values) do
      (1..20).map do |i|
        create(:stock_value, asset: stock, date: (21 - i).days.ago,
                             close: 100.0 + i, high: 105.0 + i, low: 95.0 + i)
      end
    end

    it "extracts the keyed value from a hash-returning calculator" do
      result = subclass_with_data_key.call(asset_values: asset_values, periods: [14])

      expect(result.length).to eq(1)
      expect(result.first[:data].length).to eq(asset_values.length)
    end
  end

  describe "pane inclusion" do
    context "with pane defined" do
      let(:paned_subclass) do
        Class.new(described_class) do
          def calculator_class = Indicators::SmaCalculatorService
          def colors           = { 20 => "rgb(1, 2, 3)" }
          def label_prefix     = "TEST"
          def pane             = "my_pane"
        end
      end

      it "includes the pane key in the dataset" do
        result = paned_subclass.call(asset_values: asset_values, periods: [20])

        expect(result.first[:pane]).to eq("my_pane")
      end
    end

    context "with pane nil" do
      let(:paneless_subclass) do
        Class.new(described_class) do
          def calculator_class = Indicators::SmaCalculatorService
          def colors           = { 20 => "rgb(1, 2, 3)" }
          def label_prefix     = "TEST"
        end
      end

      it "omits the pane key from the dataset" do
        result = paneless_subclass.call(asset_values: asset_values, periods: [20])

        expect(result.first).not_to have_key(:pane)
      end
    end
  end
end
