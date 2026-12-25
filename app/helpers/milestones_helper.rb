# frozen_string_literal: true

module MilestonesHelper
  DAYS_SHOWN_UP_TO = 60

  # Points for an index, a price for the rest.
  def milestone_level(market, level)
    market.currency ? article_money(level, market.currency) : article_number(level, precision: 0)
  end

  def milestone_next_text(market, live)
    level = milestone_level(market, market.next_level(live))
    level = t("milestones.points", level: level) unless market.currency
    gap = market.gap(live)
    key = "#{gap.positive? ? 'next' : 'passed'}.#{live.moving? ? 'price' : 'close'}_html"
    t("milestones.#{key}", level: level, gap: article_gap(gap, signed: false), date: l(live.date, format: :session))
  end

  def milestone_wait(days)
    days > DAYS_SHOWN_UP_TO ? correction_duration(days) : t("milestones.days", count: days)
  end

  def milestone_last_below(row)
    row.last_below_on ? l(row.last_below_on, format: t("bear_markets.date")) : t("milestones.never")
  end
end
