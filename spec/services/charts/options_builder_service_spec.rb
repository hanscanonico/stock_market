# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::OptionsBuilderService do
  describe ".call" do
    def build(**) = described_class.call(number_format: { style: "unit" }, **)

    it "writes the figures of the vertical axis in the format given" do
      expect(build[:scales][:y][:ticks]).to eq(format: { style: "unit" })
    end

    it "starts at zero only on request" do
      expect([build, build(begin_at_zero: true)].map { |options| options[:scales][:y][:beginAtZero] }).to eq([false, true])
    end

    it "zooms and pans along the dates, unless told not to", :aggregate_failures do
      zoom = build[:plugins][:zoom]

      expect(zoom[:zoom]).to include(wheel: { enabled: true, modifierKey: "ctrl" }, pinch: { enabled: true }, mode: "x")
      expect(zoom).to include(pan: { enabled: true, mode: "x", threshold: 5 }, limits: { x: { min: "original", max: "original" } })
      expect(build(enable_zoom: false)[:plugins]).to be_empty
    end
  end
end
