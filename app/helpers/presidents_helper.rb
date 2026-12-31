# frozen_string_literal: true

module PresidentsHelper
  def president_facts(index)
    facts = []
    facts << president_same_day_text(index) if index.compared?
    facts << t("#{index.scope}.rises", rises: index.rises, count: index.completed.size) if index.completed.many?
    facts << president_pace_text(index) if index.worst_and_best.uniq.many?
    facts
  end

  def president_chart_words(index)
    title = t("#{index.scope}.charts.#{index.key}")
    { title: title, label: title,
      rows: index.paced.map { |term| [president_on_chart(index, term), article_percent(term.yearly)] },
      short_names: every_other_name(index.paced.map { it.from.year }) }
  end

  def president_so_far_text(index, so_far)
    t("presidents.current_html", name: index.current.name, from: l(index.current.from, format: :session),
                                 **so_far_texts(so_far))
  end

  def president_years(index, term)
    years = "#{term.from.year}–#{term.to.year}"
    return years unless term == index.unfinished

    years = t("presidents.since", year: term.from.year) if term == index.current
    t("presidents.up_to", years: years, date: l(index.last_date, format: t("bear_markets.date")))
  end

  private

  # Short enough for one line of a phone: the table dates the last close of whoever is in office.
  def president_on_chart(index, term)
    years = term == index.current ? t("presidents.since", year: term.from.year) : president_years(index, term)
    "#{term.name}, #{years}"
  end

  def president_same_day_text(index)
    t("#{index.scope}.same_day", days: index.days, ahead: index.ahead, count: index.compared.size)
  end

  def president_pace_text(index)
    worst, best = index.worst_and_best
    t("#{index.scope}.pace", best: best.name, best_change: article_percent(best.yearly),
                             worst: worst.name, worst_change: article_percent(worst.yearly))
  end
end
