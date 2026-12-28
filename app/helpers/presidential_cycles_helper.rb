# frozen_string_literal: true

module PresidentialCyclesHelper
  def presidential_cycle_now_text(page)
    t("presidential_cycles.now", year: page.year, position: presidential_cycle_ordinal(page.year, page),
                                 start: page.first_year_of(page.year), next_year: page.year + 1,
                                 next_position: presidential_cycle_ordinal(page.year + 1, page))
  end

  def presidential_cycle_extremes_text(page)
    all = page.best(:all_terms)
    recent = page.best(:recent_terms)
    return unless all && recent

    t("presidential_cycles.extremes", count: PresidentialCycles::IndexPage::RECENT_TERMS,
                                      all: t("presidential_cycles.ordinals.#{all.position}"),
                                      all_average: article_percent(all.all_terms.average),
                                      recent: t("presidential_cycles.ordinals.#{recent.position}"),
                                      recent_average: article_percent(recent.recent_terms.average))
  end

  def presidential_cycle_chart_words(page)
    { title: t("presidential_cycles.chart.title"), label: t("presidential_cycles.chart.label"),
      series: [t("presidential_cycles.columns.all_terms"),
               t("presidential_cycles.chart.recent_terms", count: PresidentialCycles::IndexPage::RECENT_TERMS)],
      rows: page.chart.values.map do |position, averages|
        [t("presidential_cycles.positions.#{position}"), *averages.map { article_percent(it) }]
      end,
      short_names: t("presidential_cycles.chart.years") }
  end

  private

  def presidential_cycle_ordinal(year, page) = t("presidential_cycles.ordinals.#{page.position_of(year)}")
end
