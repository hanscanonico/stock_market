# frozen_string_literal: true

require "rails_helper"

RSpec.describe ColumnChartsHelper do
  describe "#column_texts" do
    it "gives the name of each column, then what the page writes of each series" do
      rows = [[2025, "+5.2%", "−0.03%"], [2026, "—", "+3.0%"]]

      expect(helper.column_texts(series: ["year's change", "worst fall"], rows: rows))
        .to eq(["2025 · year's change +5.2% · worst fall −0.03%", "2026 · year's change — · worst fall +3.0%"])
    end
  end

  describe "#column_readings" do
    it "gives the place of each text" do
      expect(helper.column_readings(Charts::Counts.new({ 2025 => [1], 2026 => [2] }), [%w[2025 one], %w[2026 two]]))
        .to eq([[25.0, 0, %w[2025 one]], [75.0, 0, %w[2026 two]]])
    end
  end

  describe "#column_names" do
    it "leaves out the columns without a short name" do
      expect(helper.column_names(Charts::Columns.new((2024..2027).index_with([1])), [nil, 2025, nil, 2027])).to eq([[2025, 37.5], [2027, 87.5]])
    end
  end
end
