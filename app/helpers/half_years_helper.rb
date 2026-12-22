# frozen_string_literal: true

module HalfYearsHelper
  def half_year_facts(index)
    [half_year_current_text(index), half_year_summers_text(index), half_year_recent_text(index)].compact
  end

  def half_year_all_year_text(index)
    amount = HalfYears::IndexPage::AMOUNT
    t("half_years.all_year", amount: article_money(amount, index.currency),
                             from: l(index.started, format: "%B %Y"), to: l(index.ended, format: "%B %Y"),
                             grown: article_money(index.grown_all_year(amount), index.currency))
  end

  # The asterisk is explained under the table.
  def half_year_change_cell(half)
    text = article_percent(half&.change)
    tag.td(half.nil? || half.complete ? text : "#{text}*", class: article_change_class(half&.change))
  end

  private

  def half_year_current_text(index)
    half = index.current
    return if half.nil?

    first_month = half.last_month << 5
    t("half_years.current_html", from: l(first_month, format: "%B %Y"), to: l(half.last_month, format: "%B %Y"),
                                 date: l(index.last_date, format: :session), change: article_percent(half.change))
  end

  def half_year_summers_text(index)
    summers = index.summers
    t("half_years.out", rises: summers.rises, total: summers.total, falls: summers.falls)
  end

  def half_year_recent_text(index)
    count = HalfYears::IndexPage::RECENT_YEARS
    return if [index.summers, index.winters].any? { |side| side.total <= count }

    t("half_years.recent", count: count, summers: index.summers.last(count).rises,
                           winters: index.winters.last(count).rises)
  end
end
