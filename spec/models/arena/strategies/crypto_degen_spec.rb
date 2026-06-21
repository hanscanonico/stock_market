# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::CryptoDegen do
  subject(:strategy) { described_class.new(config: { top_n: 2, lookback: 3 }) }

  def series(closes)
    closes.map { |close| instance_double(Assets::Value, close: close.to_d) }
  end

  it "chases short-window momentum within its (crypto) sleeve, best first" do
    pump = instance_double(Asset, symbol: "MOON")
    dump = instance_double(Asset, symbol: "REKT")
    values_by_asset = {
      pump => series([100, 100, 100, 150]),
      dump => series([100, 100, 100, 60])
    }

    ranked = strategy.score(values_by_asset, Date.current)

    expect(ranked.pluck(:asset)).to eq([pump, dump])
  end
end
