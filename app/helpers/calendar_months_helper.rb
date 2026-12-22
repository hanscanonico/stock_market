# frozen_string_literal: true

module CalendarMonthsHelper
  def calendar_month_name(month) = t("date.month_names")[month].capitalize

  def calendar_months_extremes_text(index)
    t("calendar_months.extremes", best: t("date.month_names")[index.best_month],
                                  best_average: article_percent(index.average(index.best_month)),
                                  worst: t("date.month_names")[index.worst_month],
                                  worst_average: article_percent(index.average(index.worst_month)))
  end
end
