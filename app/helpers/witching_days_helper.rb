# frozen_string_literal: true

module WitchingDaysHelper
  def witching_days_answer(market)
    all = market.all
    t("witching_days.answer", index: market.index_name, year: market.days.first.date.year, total: all.day.total,
                              share: whole_percent(all.day.rise_share), any: whole_percent(market.any_day.rise_share),
                              after: whole_percent(all.after.rise_share),
                              any_after: whole_percent(market.any_after.rise_share))
  end

  def witching_days_latest(market)
    decade = market.decades.last
    t("witching_days.latest", decade: decade.decade, share: whole_percent(decade.day.rise_share),
                              after: whole_percent(decade.after.rise_share))
  end

  def witching_days_chart_words(market, chart)
    days = chart.values.keys
    { title: t("witching_days.list.chart.title", index: market.index_name),
      label: t("witching_days.list.chart.label", index: market.index_name),
      rows: days.map { [l(it.date, format: :session), article_percent(it.after, precision: 2)] },
      short_names: first_of_each_year(days.map(&:date)) }
  end

  def witching_dates(dates) = dates.map { |date| l(date, format: :day) }.to_sentence

  def witching_group_name(group)
    return t("witching_days.decades.any") if group.decade.nil?

    safe_join([t("witching_days.decades.name", decade: group.decade),
               tag.span(t("witching_days.decades.days", count: group.day.total), class: "period-table-note")], " ")
  end

  def volume_multiple(volume) = volume ? "#{article_number(volume, precision: 1)}\u00d7" : "—"
end
