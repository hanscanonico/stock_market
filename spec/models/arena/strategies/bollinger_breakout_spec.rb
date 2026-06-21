# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::BollingerBreakout do
  subject(:strategy) { described_class.new(config: { top_n: 5, bb_period: 20 }) }

  def series(closes)
    closes.map { |close| instance_double(Assets::Value, close: close.to_d) }
  end

  it "picks assets breaking above the upper band and skips range-bound ones" do
    breakout = instance_double(Asset, symbol: "BRK")
    flat     = instance_double(Asset, symbol: "FLAT")
    values_by_asset = {
      breakout => series(([100] * 20) + [130]), # spike pushes close above the band
      flat => series([100] * 21)                # zero volatility → close sits on the band
    }

    ranked = strategy.score(values_by_asset, Date.current)

    expect(ranked.pluck(:asset)).to eq([breakout])
  end

  it "skips assets without enough history for the band period" do
    short = instance_double(Asset, symbol: "SHORT")

    expect(strategy.score({ short => series([100] * 10) }, Date.current)).to be_empty
  end
end
