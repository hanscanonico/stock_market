# frozen_string_literal: true

# The coming race's lists from mid-December, then in early January the S&P 500's members at the year's end, which the
# rules rank from January 2, until config/sp500.yml states them (ADRs 0060 and 0065).
class StockPicksRaceCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  LISTS_FROM = 15
  MEMBERS_DAYS = (2..15)

  def perform
    today = Date.current
    lists_missing(today)
    members_missing(today)
  end

  private

  def lists_missing(today)
    coming = today.year + 1
    return unless today.month == 12 && today.day >= LISTS_FROM && !StockPicksRaces.race?(coming)

    alert("the stock picks race needs the lists of #{coming}", extra: { file: StockPicksRaces::FILE.basename.to_s })
  end

  def members_missing(today)
    ended = today.year - 1
    return unless today.month == 1 && MEMBERS_DAYS.cover?(today.day) && Date.new(ended, 12, 31) > Sp500::MEMBERS_ON

    alert("the stock picks race needs the S&P 500's members at the end of #{ended}",
          extra: { file: Sp500::FILE.basename.to_s })
  end
end
