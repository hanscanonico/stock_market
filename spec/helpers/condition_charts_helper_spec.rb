# frozen_string_literal: true

require "rails_helper"

RSpec.describe ConditionChartsHelper do
  describe "#condition_chart_extremes" do
    it "writes an indicator's lowest and highest values with four significant digits" do
      rsi = Indicators::IndicatorSpec.new(kind: "rsi", period: 14, params: {}, output: "value")
      line = IndicatorAlerts::ConditionChart::Line.new(role: :watched, spec: rsi, points: "")
      pane = IndicatorAlerts::ConditionChart::Pane.new(lines: [line], level: nil, extremes: [28.123456, 72.345678])

      expect(helper.condition_chart_extremes(instance_double(IndicatorAlerts::ConditionChart), pane)).to eq("28.12 to 72.35")
    end
  end
end
