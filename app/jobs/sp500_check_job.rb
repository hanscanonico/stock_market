# frozen_string_literal: true

# S&P changes its index at least every quarter: four months with no change in config/sp500.yml means some are
# missing (ADR 0065).
class Sp500CheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  STALE_AFTER = 4.months

  def perform
    newest = Sp500.newest_change.date
    return if newest > STALE_AFTER.before(Date.current)

    alert("the S&P 500's members have no change since #{newest}: add those S&P has announced",
          extra: { file: Sp500::FILE.basename.to_s })
  end
end
