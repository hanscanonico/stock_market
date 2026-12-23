# frozen_string_literal: true

module JanuaryEffectsHelper
  def january_effect_months_text(page)
    best, worst = [page.best_month, page.worst_month].map do |month, average|
      { month: t("date.month_names")[month], gap: article_percent(average.gap, precision: 2, unit: false) }
    end
    t("january_effects.extremes", best: best[:month], best_gap: best[:gap],
                                  worst: worst[:month], worst_gap: worst[:gap])
  end
end
