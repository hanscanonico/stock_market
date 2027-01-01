# frozen_string_literal: true

# One close on December 31 of each year, growing by +rate+ percent a year.
module YearEndCloses
  def seed_december_closes(asset, years, rate:)
    seed_asset_values(asset, years.map { |year| Date.new(year, 12, 31) }) do |_, i|
      { close: 100.0 * ((1 + (rate / 100.0))**i) }
    end
  end

  # The year's last session, at +change+ percent from the year before.
  def seed_last_close(asset, change:, on: Date.new(2026, 12, 31))
    before = asset.asset_values.where(date: ...on).order(:date).last.close
    seed_asset_values(asset, [on]) { { close: before * (1 + (change / 100.0)) } }
  end
end

RSpec.configure do |config|
  config.include YearEndCloses
end
