# frozen_string_literal: true

module ComparisonsHelper
  def comparison_title(pair) = t("compare.show.title", **pair.to_h)

  def comparison_period(window)
    return t("compare.windows.finished_year", year: window.year) if window.year

    t("compare.windows.#{window.label}")
  end

  def comparison_answer(page)
    values = { **page.heading_values, date: l(page.end_date, format: :session) }
    sentences = page.answered_windows.map do |window|
      first, second = window.changes.map { |change| comparison_change(change) }
      t("compare.answer.#{window.label}_html", **values, first_change: first, second_change: second)
    end
    tag.p(safe_join(sentences, " "), class: "mt-3") if sentences.any?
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
