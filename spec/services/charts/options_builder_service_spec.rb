# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::OptionsBuilderService do
  describe ".call" do
    def build(**) = described_class.call(title: "AAPL", y_axis_label: "Price ($)", number_format: { style: "unit" }, **)

    it "fills its container, without an opening animation", :aggregate_failures do
      expect(build).to include(responsive: true, maintainAspectRatio: false, animation: false,
                               interaction: { intersect: false, mode: "index" })
      expect(build[:plugins]).to include(legend: { display: true, position: "top" }, tooltip: { mode: "index", intersect: false })
    end

    it "names the chart and its axes", :aggregate_failures do
      expect(build[:plugins][:title][:text]).to eq("AAPL")
      expect(build[:scales].transform_values { |scale| scale[:title][:text] }).to eq(x: "Date", y: "Price ($)")
    end

    it "writes the figures of the vertical axis in the format given" do
      expect(build[:scales][:y][:ticks]).to eq(format: { style: "unit" })
    end

    it "starts at zero only on request" do
      expect([build, build(begin_at_zero: true)].map { |options| options[:scales][:y][:beginAtZero] }).to eq([false, true])
    end

    it "zooms and pans along the dates, unless told not to", :aggregate_failures do
      zoom = build[:plugins][:zoom]

      expect(zoom[:zoom]).to include(wheel: { enabled: true, speed: 0.1 }, pinch: { enabled: true }, mode: "x")
      expect(zoom).to include(pan: { enabled: true, mode: "x", threshold: 5 }, limits: { x: { min: "original", max: "original" } })
      expect(build(enable_zoom: false)[:plugins]).not_to have_key(:zoom)
    end
  end

  describe ".dataset_colors" do
    context "when type is :main" do
      it "returns main stock colors" do
        result = described_class.dataset_colors(:main)

        expect(result).to eq(
          border: "rgb(14, 92, 58)",
          background: "rgba(14, 92, 58, 0.18)"
        )
      end
    end

    context "when type is :comparison" do
      it "returns comparison stock colors" do
        result = described_class.dataset_colors(:comparison)

        expect(result).to eq(
          border: "rgb(44, 82, 130)",
          background: "rgba(44, 82, 130, 0.18)"
        )
      end
    end

    context "when type is unknown" do
      it "defaults to main stock colors" do
        result = described_class.dataset_colors(:unknown)

        expect(result).to eq(
          border: "rgb(14, 92, 58)",
          background: "rgba(14, 92, 58, 0.18)"
        )
      end
    end

    context "when type is nil" do
      it "defaults to main stock colors" do
        result = described_class.dataset_colors(nil)

        expect(result).to eq(
          border: "rgb(14, 92, 58)",
          background: "rgba(14, 92, 58, 0.18)"
        )
      end
    end
  end
end
