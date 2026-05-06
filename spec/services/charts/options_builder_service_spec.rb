# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::OptionsBuilderService do
  describe ".call" do
    context "when type is :stock_price" do
      it "builds chart options with stock price defaults" do
        result = described_class.call(type: :stock_price)

        expect(result).to be_a(Hash)
        expect(result[:responsive]).to be true
        expect(result[:maintainAspectRatio]).to be false
        expect(result[:interaction]).to eq(intersect: false, mode: "index")
        expect(result[:scales][:y][:title][:text]).to eq("Price ($)")
        expect(result[:scales][:y][:beginAtZero]).to be false
        expect(result[:plugins][:zoom]).to be_present
      end

      context "when provided" do
        it "uses custom title" do
          result = described_class.call(type: :stock_price, title: "Custom Title")

          expect(result[:plugins][:title][:text]).to eq("Custom Title")
        end
      end

      context "when provided" do
        it "uses custom y_axis_label" do
          result = described_class.call(type: :stock_price, y_axis_label: "Custom Label")

          expect(result[:scales][:y][:title][:text]).to eq("Custom Label")
        end
      end

      context "when enable_zoom is false" do
        it "disables zoom" do
          result = described_class.call(type: :stock_price, enable_zoom: false)

          expect(result[:plugins][:zoom]).to be_nil
        end
      end
    end

    context "when type is :investment_simulation" do
      it "builds chart options with investment simulation defaults" do
        result = described_class.call(type: :investment_simulation)

        expect(result).to be_a(Hash)
        expect(result[:responsive]).to be true
        expect(result[:maintainAspectRatio]).to be false
        expect(result[:scales][:y][:title][:text]).to eq("Amount ($)")
        expect(result[:scales][:y][:beginAtZero]).to be false
        expect(result[:plugins][:title][:text]).to eq("Investment Growth Over Time")
      end

      context "when provided" do
        it "uses custom title" do
          result = described_class.call(type: :investment_simulation, title: "Custom Investment Title")

          expect(result[:plugins][:title][:text]).to eq("Custom Investment Title")
        end
      end

      it "enables zoom by default" do
        result = described_class.call(type: :investment_simulation)

        expect(result[:plugins][:zoom]).to be_present
      end

      context "when explicitly requested" do
        it "enables zoom" do
          result = described_class.call(type: :investment_simulation, enable_zoom: true)

          expect(result[:plugins][:zoom]).to be_present
        end
      end
    end

    context "with zoom enabled" do
      it "includes zoom plugin options" do
        result = described_class.call(type: :stock_price, enable_zoom: true)

        zoom_options = result[:plugins][:zoom]
        expect(zoom_options[:zoom][:wheel][:enabled]).to be true
        expect(zoom_options[:zoom][:wheel][:speed]).to eq(0.1)
        expect(zoom_options[:zoom][:pinch][:enabled]).to be true
        expect(zoom_options[:zoom][:mode]).to eq("x")
        expect(zoom_options[:pan][:enabled]).to be true
        expect(zoom_options[:pan][:mode]).to eq("x")
        expect(zoom_options[:limits][:x]).to eq(min: "original", max: "original")
      end
    end

    context "with scales configuration" do
      it "includes x-axis scale options" do
        result = described_class.call(type: :stock_price)

        expect(result[:scales][:x][:display]).to be true
        expect(result[:scales][:x][:title][:display]).to be true
        expect(result[:scales][:x][:title][:text]).to eq("Date")
      end

      it "respects begin_at_zero parameter" do
        result_zero = described_class.call(type: :stock_price, begin_at_zero: true)
        result_no_zero = described_class.call(type: :stock_price, begin_at_zero: false)

        expect(result_zero[:scales][:y][:beginAtZero]).to be true
        expect(result_no_zero[:scales][:y][:beginAtZero]).to be false
      end
    end

    context "with plugins configuration" do
      it "includes legend options" do
        result = described_class.call(type: :stock_price)

        expect(result[:plugins][:legend][:display]).to be true
        expect(result[:plugins][:legend][:position]).to eq("top")
      end

      it "includes tooltip options" do
        result = described_class.call(type: :stock_price)

        expect(result[:plugins][:tooltip][:mode]).to eq("index")
        expect(result[:plugins][:tooltip][:intersect]).to be false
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
