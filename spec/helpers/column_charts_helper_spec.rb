# frozen_string_literal: true

require "rails_helper"

RSpec.describe ColumnChartsHelper do
  describe "#column_chart_readings" do
    it "gives the place of each column, then its name and what the page writes of each series" do
      readings = helper.column_chart_readings(Charts::Columns.new({ 2025 => [5.2, -0.03], 2026 => [nil, 3] }),
                                              series: ["year's change", "worst fall"],
                                              rows: [[2025, "+5.2%", "−0.03%"], [2026, "—", "+3.0%"]])

      expect(readings).to eq([[25.0, 0, "2025 · year's change +5.2% · worst fall −0.03%"], [75.0, 0, "2026 · year's change — · worst fall +3.0%"]])
    end
  end

  describe "#column_chart_names" do
    it "leaves out the columns without a short name" do
      expect(helper.column_chart_names(Charts::Columns.new((2024..2027).index_with([1])), [nil, 2025, nil, 2027])).to eq([[2025, 37.5], [2027, 87.5]])
    end
  end
end
