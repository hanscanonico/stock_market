# frozen_string_literal: true

module CompareSeeding
  RECENT_DAYS = 40

  # Rising closes from +from+ to +to+: each weekday of the last weeks and one a week before, to keep the specs fast.
  def seed_closes(asset, from:, to:, start: 100.0, step: 0.1)
    dates = (from..to).select { |date| date == from || date.friday? || (date.on_weekday? && date > to - RECENT_DAYS) }
    seed_asset_values(asset, dates) { |_date, i| { close: start + (i * step) } }
  end
end

RSpec.configure do |config|
  config.include CompareSeeding
end
