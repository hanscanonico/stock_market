# frozen_string_literal: true

module PresidentsHelper
  def president_facts(index)
    facts = []
    facts << president_current_text(index) if index.current
    facts << president_same_day_text(index) if index.compared?
    facts << t("presidents.rises", rises: index.rises, count: index.completed.size) if index.completed.many?
    facts << president_pace_text(index) if index.worst_and_best.uniq.many?
    facts
  end

  def president_years(index, term)
    return t("presidents.since", year: term.from.year) if term == index.current

    years = "#{term.from.year}–#{term.to.year}"
    return years unless term == index.unfinished

    t("presidents.up_to", years: years, date: l(index.last_date, format: t("bear_markets.date")))
  end

  private

  def president_current_text(index)
    t("presidents.current_html", name: index.current.name, change: article_percent(index.current.change),
                                 from: l(index.current.from, format: :session),
                                 date: l(index.last_date, format: :session))
  end

  def president_same_day_text(index)
    t("presidents.same_day", days: index.days, ahead: index.ahead, count: index.compared.size)
  end

  def president_pace_text(index)
    worst, best = index.worst_and_best
    t("presidents.pace", best: best.name, best_change: article_percent(best.yearly),
                         worst: worst.name, worst_change: article_percent(worst.yearly))
  end
end
