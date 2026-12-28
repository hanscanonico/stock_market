# frozen_string_literal: true

require "rails_helper"

RSpec.describe SmallChartsHelper do
  it "keeps in the legend the room of the longest text that each key takes" do
    readings = [[0, 0, ["Jan 2020", "Overnight $100"]], [50, 0, ["Feb 2020", "Overnight $1,000"]], [100, 0, ["Mar 2020", "Overnight $90"]]]

    expect(helper.chart_legend(readings)).to eq([["Mar 2020", "Jan 2020"], ["Overnight $90", "Overnight $1,000"]])
  end

  it "reads a point in one text for a chart whose legend stays" do
    expect(helper.readings_in_one([[50, 0, ["Feb 2020", "Overnight $1,000"]]])).to eq([[50, 0, "Feb 2020 · Overnight $1,000"]])
  end
end
