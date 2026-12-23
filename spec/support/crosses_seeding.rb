# frozen_string_literal: true

# A rise that turns back, then a fall that turns back: both take the ADX above 25 and the stochastic past 80 and 20.
module CrossesSeeding
  # One step up and one down in turn: no trend, so the ADX falls towards 0.
  FLAT = ->(count, around) { Array.new(count) { |i| around + (i % 2) } }
  CLOSES = [*FLAT.call(80, 100), *(102..130).step(2), *FLAT.call(80, 110),
            *(81..109).step(2).to_a.reverse, *FLAT.call(80, 100)].freeze

  def seed_crosses(asset, from: Date.new(1990, 1, 2))
    days = (from..).lazy.select(&:on_weekday?).first(CLOSES.size)
    seed_asset_values(asset, days) do |_date, i|
      { open: CLOSES[i], high: CLOSES[i] + 1, low: CLOSES[i] - 1, close: CLOSES[i] }
    end
    days
  end
end

RSpec.configure { |config| config.include CrossesSeeding }
