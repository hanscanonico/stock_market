# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::Goldbug do
  subject(:strategy) { described_class.new(config: { top_n: 2, lookback: 5 }) }

  def series(closes)
    closes.map { |close| instance_double(Assets::Value, close: close.to_d) }
  end

  it "rides trailing-return momentum within its (commodity) sleeve, best first" do
    up   = instance_double(Asset, symbol: "GOLD")
    down = instance_double(Asset, symbol: "TIN")
    values_by_asset = {
      up => series([100, 100, 100, 100, 100, 120]),
      down => series([100, 100, 100, 100, 100, 90])
    }

    ranked = strategy.score(values_by_asset, Date.current)

    expect(ranked.pluck(:asset)).to eq([up, down])
  end
end
