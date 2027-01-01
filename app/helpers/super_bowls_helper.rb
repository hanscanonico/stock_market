# frozen_string_literal: true

module SuperBowlsHelper
  def super_bowl_current_text(year)
    t("super_bowls.current", year: year.year, team: year.team, call: t("super_bowls.calls.#{year.conference}"),
                             conference: t("super_bowls.conferences.#{year.conference}"))
  end

  def super_bowls_chart_words(chart)
    years = chart.values.keys
    { title: t("super_bowls.chart.title"), label: t("super_bowls.chart.label"),
      rows: years.map { [it.year, it.team, t("super_bowls.conferences.#{it.conference}"), article_percent(it.change)] },
      short_names: super_bowl_side_names(years) }
  end

  def super_bowl_verdict(year)
    return "—" unless year.full?

    t("super_bowls.verdicts.#{year.right? ? 'right' : 'wrong'}")
  end

  private

  # Each conference is named under the middle of its years.
  def super_bowl_side_names(years)
    years.chunk_while { |year, following| year.conference == following.conference }.flat_map do |side|
      Array.new(side.size).tap { |names| names[side.size / 2] = t("super_bowls.sides.#{side.first.conference}") }
    end
  end
end
