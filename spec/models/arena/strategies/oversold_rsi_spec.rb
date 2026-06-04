# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::OversoldRsi do
  subject(:strategy) { described_class.new(config: { top_n: 5, rsi_period: 14, max_rsi: 35 }) }

  def series(closes)
    closes.map { |close| instance_double(Assets::Value, close: close.to_d) }
  end

  it "picks oversold assets (low RSI) and excludes overbought ones" do
    oversold   = instance_double(Asset, symbol: "DOWN")
    overbought = instance_double(Asset, symbol: "UP")
    values_by_asset = {
      oversold => series((1..25).map { |i| 130 - i }), # monotonic decline → RSI ~0
      overbought => series((1..25).map { |i| 100 + i }) # monotonic rise → RSI ~100
    }

    ranked = strategy.score(values_by_asset, Date.current)

    expect(ranked.pluck(:asset)).to eq([oversold])
  end

  it "skips assets without enough history for the RSI period" do
    short = instance_double(Asset, symbol: "SHORT")

    expect(strategy.score({ short => series([100, 99, 98]) }, Date.current)).to be_empty
  end
end
