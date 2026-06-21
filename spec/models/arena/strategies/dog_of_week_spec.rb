# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::DogOfWeek do
  subject(:strategy) { described_class.new(config: { top_n: 5, lookback: 5 }) }

  def series(closes)
    closes.map { |close| instance_double(Assets::Value, close: close.to_d) }
  end

  it "ranks the biggest recent losers first" do
    big_loser   = instance_double(Asset, symbol: "DOG")
    small_loser = instance_double(Asset, symbol: "MEH")
    winner      = instance_double(Asset, symbol: "WIN")
    values_by_asset = {
      big_loser => series([100, 100, 100, 100, 100, 70]),
      small_loser => series([100, 100, 100, 100, 100, 95]),
      winner => series([100, 100, 100, 100, 100, 120])
    }

    ranked = strategy.score(values_by_asset, Date.current)

    expect(ranked.pluck(:asset)).to eq([big_loser, small_loser, winner])
  end

  it "skips assets with insufficient history" do
    short = instance_double(Asset, symbol: "SHORT")

    expect(strategy.score({ short => series([100, 99]) }, Date.current)).to be_empty
  end
end
