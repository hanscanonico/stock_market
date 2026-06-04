# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::Momentum5d do
  subject(:strategy) { described_class.new(config: { top_n: 2, lookback: 5 }) }

  def values_for(closes)
    closes.map { |close| instance_double(Assets::Value, close: close.to_d) }
  end

  it "ranks assets by trailing return, best first" do
    up   = instance_double(Asset, symbol: "UP")
    down = instance_double(Asset, symbol: "DOWN")
    flat = instance_double(Asset, symbol: "FLAT")
    values_by_asset = {
      up => values_for([100, 100, 100, 100, 100, 120]),
      down => values_for([100, 100, 100, 100, 100, 90]),
      flat => values_for([100, 100, 100, 100, 100, 100])
    }

    ranked = strategy.score(values_by_asset, Date.current)

    expect(ranked.pluck(:asset)).to eq([up, flat, down])
  end

  it "skips assets with insufficient history" do
    short = instance_double(Asset, symbol: "SHORT")

    expect(strategy.score({ short => values_for([100, 101]) }, Date.current)).to be_empty
  end
end
