# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::AllWeather do
  subject(:strategy) { described_class.new(config: { top_n: 5, lookback: 5 }) }

  def series(closes)
    closes.map { |close| instance_double(Assets::Value, close: close.to_d) }
  end

  it "prefers the lowest-volatility asset" do
    calm = instance_double(Asset, symbol: "CALM")
    wild = instance_double(Asset, symbol: "WILD")
    values_by_asset = {
      wild => series([100, 120, 90, 130, 80, 125]),
      calm => series([100, 101, 100, 101, 100, 101])
    }

    ranked = strategy.score(values_by_asset, Date.current)

    expect(ranked.first[:asset]).to eq(calm)
  end

  it "skips assets without enough history for the lookback" do
    short = instance_double(Asset, symbol: "SHORT")

    expect(strategy.score({ short => series([100, 101]) }, Date.current)).to be_empty
  end
end
