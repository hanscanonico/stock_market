# frozen_string_literal: true

module MarketHolidaysSeeding
  # Steady S&P 500 closes on the weekdays of +days+ but the +shut+ ones, which move on the days of +changes+.
  def seed_holiday_market(days, shut:, changes: {})
    shut = shut.map { Date.iso8601(it) }
    seed_steady_closes(create(:index, symbol: "^GSPC"), days.reject { shut.include?(it) }, changes)
  end
end

RSpec.configure do |config|
  config.include MarketHolidaysSeeding
end
