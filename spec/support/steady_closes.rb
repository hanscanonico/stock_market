# frozen_string_literal: true

module SteadyCloses
  # Closes of 100 on each weekday, which move on the days of +changes+ alone: { "2020-04-01" => 1.1 }.
  def seed_steady_closes(asset, days, changes)
    close = 100.0
    closes = days.select(&:on_weekday?).index_with { |date| close *= changes.fetch(date.to_s, 1) }
    seed_asset_values(asset, closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end
end

RSpec.configure do |config|
  config.include SteadyCloses
end
