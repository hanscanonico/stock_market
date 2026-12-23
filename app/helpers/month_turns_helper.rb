# frozen_string_literal: true

module MonthTurnsHelper
  def month_turns_answer(market)
    t("month_turns.answer", index: market.name, year: market.first_year, **month_turn_averages(market.overall))
  end

  def month_turns_latest(market)
    decade = market.decades.last
    t("month_turns.latest", decade: decade.label, **month_turn_averages(decade))
  end

  def month_turns_total(market)
    turns = market.overall.turns
    others = market.overall.others
    t("month_turns.total", turns: article_percent(turns.total, precision: 0),
                           turn_count: article_number(turns.count, precision: 0),
                           others: article_percent(others.total, precision: 0),
                           other_count: article_number(others.count, precision: 0))
  end

  def month_turn_average(sessions) = article_percent(sessions.average&.round(2), precision: 2)

  def month_turn_period(period)
    period.label ? t("month_turns.decade", decade: period.label) : t("month_turns.whole")
  end

  private

  def month_turn_averages(period)
    { turns: month_turn_average(period.turns), others: month_turn_average(period.others) }
  end
end
