# frozen_string_literal: true

module AverageCrossesHelper
  MOST_YEARS_BY_DECADE = 50

  def cross_state_text(index)
    t("average_crosses.state.#{index.last_cross.golden ? 'golden' : 'death'}_html",
      cross: l(index.last_cross.date, format: :session))
  end

  def cross_now_text(cross, gap)
    t("average_crosses.now.#{cross}#{'_so_far' if gap.moving?}", date: l(gap.date, format: :session))
  end

  def cross_gap_now_text(gap)
    t("average_crosses.now.#{gap.size.positive? ? 'above' : 'below'}", gap: cross_gap_text(gap.size.abs),
                                                                       as_of: as_of_text(gap))
  end

  def cross_summary_texts(index)
    [t("average_crosses.count", year: index.first_date.year, golden: index.count(golden: true),
                                death: index.count(golden: false)),
     cross_year_after_text(index.outcomes), cross_buy_back_text(index), cross_deepest_text(index.deepest)].compact
  end

  def cross_outcome_note(kind, outcome)
    return if outcome.total.zero?
    return cross_rise_share(outcome) if kind == :any

    t("average_crosses.after.cases", rises: outcome.rises, total: outcome.total)
  end

  def crosses_chart_words(index)
    spells = index.chart.values.keys
    { title: t("average_crosses.chart.title"), label: t("average_crosses.chart.label", name: index.name),
      rows: spells.map { |spell| [cross_spell_dates(spell), article_percent(spell.change)] },
      short_names: cross_years(spells.map { |spell| spell.death.date.year }) }
  end

  def cross_year_after_text(outcomes, key: "average_crosses.year_after")
    golden, death, any = outcomes.values_at(:golden, :death, :any).map(&:last)
    return if [golden, death].any? { |outcome| outcome.total.zero? }

    t(key, death: death.rises, deaths: death.total,
           golden: golden.rises, goldens: golden.total, usual: cross_rise_share(any))
  end

  private

  def cross_spell_dates(spell)
    t("average_crosses.chart.dates", death: l(spell.death.date, format: :session),
                                     golden: l(spell.golden.date, format: :session))
  end

  # The crosses come at no fixed pace: only the first of each period has its year under it.
  def cross_years(years)
    period = years.last - years.first > MOST_YEARS_BY_DECADE ? 20 : 10
    [nil, *years].each_cons(2).map { |before, year| year if before.nil? || before / period != year / period }
  end

  # Often under 0.05% on the day of a cross, when "0.0% above" would say nothing.
  def cross_gap_text(gap)
    gap < 0.1 ? t("average_crosses.small_gap") : article_percent(gap, signed: false)
  end

  def cross_buy_back_text(index)
    changes = index.finished.map(&:change)
    t("average_crosses.buy_back", higher: changes.count(&:positive?), total: changes.size) if changes.any?
  end

  def cross_deepest_text(spell)
    return unless spell&.change&.negative?

    t("average_crosses.deepest", change: article_percent(spell.change.abs, signed: false),
                                 death: l(spell.death.date, format: :session),
                                 golden: l(spell.golden.date, format: :session))
  end

  def cross_rise_share(outcome) = article_percent(outcome.rises * 100.0 / outcome.total, signed: false, precision: 0)
end
