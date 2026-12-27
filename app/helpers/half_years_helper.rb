# frozen_string_literal: true

module HalfYearsHelper
  def half_year_facts(index)
    [half_year_summers_text(index), half_year_recent_text(index)].compact
  end

  def half_year_so_far_text(so_far)
    last_month = Assets::HalfYearsService.last_month_of_half(so_far.date)
    t("half_years.current_html", from: l(last_month << 5, format: "%B %Y"), to: l(last_month, format: "%B %Y"),
                                 **so_far_texts(so_far))
  end

  def half_year_all_year_text(index)
    amount = HalfYears::IndexPage::AMOUNT
    t("half_years.all_year", amount: article_money(amount, index.currency),
                             from: l(index.started, format: "%B %Y"), to: l(index.ended, format: "%B %Y"),
                             grown: article_money(index.grown_all_year(amount), index.currency))
  end

  def half_year_chart_words(index)
    amount = article_money(HalfYears::IndexPage::AMOUNT, index.currency)
    halves = Assets::CalendarMonthsService::HALVES.keys.map { |half| t("calendar_months.halves.#{half}") }
    { title: growth_chart_title(amount), names: [*halves, t("half_years.chart.all_year")],
      label: t("half_years.chart.label", name: index.name, amount: amount) }
  end

  # The asterisk is explained under the table.
  def half_year_change_cell(half)
    text = article_percent(half&.change)
    tag.td(half.nil? || half.complete ? text : "#{text}*", class: article_change_class(half&.change))
  end

  private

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
