# frozen_string_literal: true

module JanuaryEffectsHelper
  def january_effect_months_text(page)
    best, worst = [page.best_month, page.worst_month].map do |month, average|
      { month: t("date.month_names")[month], gap: article_percent(average.gap, precision: 2, unit: false) }
    end
    t("january_effects.extremes", best: best[:month], best_gap: best[:gap],
                                  worst: worst[:month], worst_gap: worst[:gap])
  end

  def january_effect_months_chart_words(chart)
    gaps = chart.values.map { |month, (gap)| [calendar_month_name(month), january_effect_gap(gap, precision: 2)] }
    short_names = t("date.abbr_month_names").values_at(*chart.values.keys)
    january_effect_chart_words("months", gaps).merge(short_names: short_names)
  end

  def january_effect_years_chart_words(chart)
    gaps = chart.values.map { |year, (gap)| [year, january_effect_gap(gap, precision: 1)] }
    january_effect_chart_words("years", gaps).merge(short_names: year_names(chart.values.keys))
  end

  private

  def january_effect_chart_words(key, gaps)
    title = t("january_effects.charts.#{key}")
    { title: title, label: title, unit: false, rows: gaps }
  end

  def january_effect_gap(gap, precision:) = article_percent(gap, precision: precision, unit: false)
end
