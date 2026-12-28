# frozen_string_literal: true

module CalendarMonthsHelper
  def calendar_month_name(month) = t("date.month_names")[month].capitalize

  def calendar_months_chart_words(index)
    series = %w[all_years recent_years].map do |years|
      t("calendar_months.columns.#{years}", count: Assets::CalendarMonthsService::RECENT_YEARS)
    end
    { title: t("calendar_months.chart.title"), label: t("calendar_months.chart.label", name: index.name),
      series: series,
      rows: index.chart.values.map do |month, averages|
        [calendar_month_name(month), *averages.map { article_percent(it) }]
      end,
      short_names: t("date.abbr_month_names").compact }
  end

  def month_so_far_text(so_far)
    t("calendar_months.month_so_far_html", month: l(so_far.date, format: "%B %Y").upcase_first, **so_far_texts(so_far))
  end

  def rally_so_far_text(period, so_far)
    from, to = [period.first_day, period.last_day].map { |day| l(day, format: :session) }
    t("calendar_months.rallies.so_far_html", from: from, to: to, **so_far_texts(so_far))
  end

  def calendar_months_extremes_text(index)
    t("calendar_months.extremes", best: t("date.month_names")[index.best_month],
                                  best_average: article_percent(index.average(index.best_month)),
                                  worst: t("date.month_names")[index.worst_month],
                                  worst_average: article_percent(index.average(index.worst_month)))
  end
end
