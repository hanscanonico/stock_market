# frozen_string_literal: true

module ComparisonsHelper
  def comparison_period(window)
    return t("compare.windows.finished_year", year: window.year) if window.year

    t("compare.windows.#{window.label}")
  end

  def comparison_change(value)
    tag.span(article_percent(value, precision: 2), class: ["article-figure", article_change_class(value, precision: 2)])
  end

  def comparison_below_high(year_range)
    return tag.span("—", class: "article-figure-missing") unless year_range.is_a?(Assets::YearRange)
    return t("compare.show.at_high") if year_range.position == :at_high

    tag.span(article_percent(year_range.percent_below_high, signed: false, precision: 2), class: "article-figure")
  end
end
