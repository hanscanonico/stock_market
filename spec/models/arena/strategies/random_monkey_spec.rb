# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::RandomMonkey do
  subject(:strategy) { described_class.new(config: { seed_salt: "test" }) }

  def universe
    %w[AAA BBB CCC DDD].index_with { [instance_double(Assets::Value, close: 100)] }
                       .transform_keys { |sym| instance_double(Asset, symbol: sym) }
  end

  it "produces a deterministic ranking for the same date and salt" do
    map = universe
    first  = strategy.score(map, Date.new(2026, 1, 1)).map { |pick| pick[:asset].symbol }
    second = strategy.score(map, Date.new(2026, 1, 1)).map { |pick| pick[:asset].symbol }

    expect(first).to eq(second)
  end

  it "includes every asset that has data" do
    expect(strategy.score(universe, Date.current).size).to eq(4)
  end
end
