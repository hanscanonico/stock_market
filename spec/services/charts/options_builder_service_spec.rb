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

      expect(zoom[:zoom]).to include(wheel: { enabled: true, speed: 0.1, modifierKey: "ctrl" }, pinch: { enabled: true }, mode: "x")
      expect(zoom).to include(pan: { enabled: true, mode: "x", threshold: 5 }, limits: { x: { min: "original", max: "original" } })
      expect(build(enable_zoom: false)[:plugins]).not_to have_key(:zoom)
    end
  end
end
