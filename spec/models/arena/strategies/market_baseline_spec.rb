# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::MarketBaseline do
  subject(:strategy) { described_class.new(config: { top_n: 10 }) }

  def values(volume)
    [instance_double(Assets::Value, close: 100.to_d, volume: volume)]
  end

  it "ranks by latest volume, most traded first" do
    big   = instance_double(Asset, symbol: "BIG")
    small = instance_double(Asset, symbol: "SMALL")

    ranked = strategy.score({ small => values(1_000), big => values(9_000) }, Date.current)

    expect(ranked.pluck(:asset)).to eq([big, small])
  end

  it "skips assets missing volume" do
    novol = instance_double(Asset, symbol: "NV")

    expect(strategy.score({ novol => values(nil) }, Date.current)).to be_empty
  end
end
