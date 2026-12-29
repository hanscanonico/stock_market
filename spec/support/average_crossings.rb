# frozen_string_literal: true

module AverageCrossings
  # Closes of 100, then the last two as given: the 200-day average stays near 100.
  def seed_average_crossing(asset, before:, last:, on:, volume: 1_000_000)
    closes = [*Array.new(210, 100.0), before, last]
    dates = Array.new(closes.size) { |i| on - (closes.size - 1 - i) }
    seed_asset_values(asset, dates) { |_date, i| { close: closes[i], volume: volume } }
  end
end

RSpec.configure do |config|
  config.include AverageCrossings
end
