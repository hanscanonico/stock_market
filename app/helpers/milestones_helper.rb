# frozen_string_literal: true

module MilestonesHelper
  DAYS_SHOWN_UP_TO = 60

  # Points for an index, a price for the rest.
  def milestone_level(market, level)
    market.currency ? article_money(level, market.currency) : article_number(level, precision: 0)
  end

  def milestone_next_text(market)
    close, level = [market.last_close, market.next_level].map do |value|
      text = milestone_level(market, value)
      market.currency ? text : t("milestones.points", level: text)
    end
    t("milestones.next_html", date: l(market.last_date, format: :session), close: close, level: level,
                              gap: article_percent(market.gap, signed: false))
  end

  def milestone_wait(days)
    days > DAYS_SHOWN_UP_TO ? correction_duration(days) : t("milestones.days", count: days)
  end

  def milestone_last_below(market, row)
    if row.last_below_on.nil? then t("milestones.never")
    elsif market.below?(row) then t("milestones.below_now")
    else l(row.last_below_on, format: t("bear_markets.date"))
    end
  end
end
