# frozen_string_literal: true

require "rails_helper"

RSpec.describe Drawdowns::ShowPage do
  def drawn(symbol, **closes)
    dates = closes.keys.map { |day| Date.parse(day.to_s) }
    seed_asset_values(create(:stock, symbol: symbol), dates) { |_date, i| { close: closes.values[i] } }
    described_class.build(symbol: symbol).chart.points.map { |point| [point.date, point.fall] }
  end

  it "starts the chart of Airbus on the first day of its page, below the record of before" do
    expect(drawn("AIR.PA", "2005-12-15": 100, "2005-12-30": 80, "2006-01-16": 90, "2006-02-10": 110, "2006-03-10": 66))
      .to eq([[Date.new(2006, 1, 16), -10.0], [Date.new(2006, 2, 10), 0.0], [Date.new(2006, 3, 10), -40.0]])
  end

  it "starts a chart after the fall that may have begun before our prices" do
    expect(drawn("MC.PA", "2020-01-15": 100, "2020-01-31": 40, "2020-02-14": 110, "2020-03-13": 66))
      .to eq([[Date.new(2020, 2, 14), 0.0], [Date.new(2020, 3, 13), -40.0]])
  end

  it "draws the first fall of a stock whose prices start on its first day on the market" do
    expect(drawn("TSLA", "2020-01-15": 100, "2020-01-31": 40, "2020-02-14": 110))
      .to eq([[Date.new(2020, 1, 31), -60.0], [Date.new(2020, 2, 14), 0.0]])
  end
end
