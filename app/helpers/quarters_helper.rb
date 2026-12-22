# frozen_string_literal: true

module QuartersHelper
  def quarter_name(quarter) = t("quarters.name", number: quarter.number, year: quarter.year)

  def quarter_facts(index)
    facts = []
    facts << quarter_latest_text(index) if index.latest
    facts << quarter_rises_text(index) if index.complete.any?
    facts << quarter_averages_text(index) if index.seasons.many?
    facts << quarter_extremes_text(index) if index.complete.many?
    facts
  end

  # The asterisk is explained under the table.
  def quarter_change_cell(period)
    text = article_percent(period&.change, unit: false)
    tag.td(period.nil? || period.complete ? text : "#{text}*", class: article_change_class(period&.change))
  end

  private

  def quarter_latest_text(index)
    t("quarters.latest_html", name: quarter_name(index.latest), change: article_percent(index.latest.change),
                              date: l(index.last_date, format: :session))
  end

  def quarter_rises_text(index)
    t("quarters.rises", year: index.complete.first.year, share: whole_percent(index.rise_share))
  end

  def quarter_averages_text(index)
    lowest, highest = index.seasons.minmax_by(&:average)
    t("quarters.averages", highest: t("quarters.ordinals.q#{highest.number}"), high: article_percent(highest.average),
                           lowest: t("quarters.ordinals.q#{lowest.number}"), low: article_percent(lowest.average))
  end

  def quarter_extremes_text(index)
    worst, best = index.complete.minmax_by(&:change)
    t("quarters.extremes", best: quarter_name(best), best_change: article_percent(best.change),
                           worst: quarter_name(worst), worst_change: article_percent(worst.change))
  end
end
