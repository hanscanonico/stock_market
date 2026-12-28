# frozen_string_literal: true

module MonthTurnsHelper
  def month_turns_answer(index)
    t("month_turns.answer", index: index.name, year: index.first_year, **month_turn_averages(index.overall))
  end

  def month_turns_latest(index)
    decade = index.decades.last
    t("month_turns.latest", decade: decade.label, **month_turn_averages(decade))
  end

  def month_turns_total(index)
    turns = index.overall.turns
    others = index.overall.others
    t("month_turns.total", turns: article_percent(turns.total, precision: 0),
                           turn_count: article_number(turns.count, precision: 0),
                           others: article_percent(others.total, precision: 0),
                           other_count: article_number(others.count, precision: 0))
  end

  def month_turn_so_far_text(turn, so_far)
    t("month_turns.so_far_html", **month_turn_dates(turn), **so_far_texts(so_far))
  end

  def month_turn_next_text(turn) = t("month_turns.next", **month_turn_dates(turn))

  def month_turns_chart_words(index)
    averages = index.chart.values
    { title: t("month_turns.chart.title"), label: t("month_turns.chart.label", name: index.name),
      series: %w[turns others].map { |sessions| t("month_turns.chart.#{sessions}") },
      rows: averages.map do |decade, values|
        [t("month_turns.decade", decade: decade), *values.map { month_turn_average(it) }]
      end,
      short_names: averages.keys.map { |decade| t("month_turns.chart.decade", decade: decade) } }
  end

  def month_turn_average(average) = article_percent(average&.round(2), precision: 2)

  def month_turn_period(period)
    period.label ? t("month_turns.decade", decade: period.label) : t("month_turns.whole")
  end

  private

  def month_turn_dates(turn)
    { from: turn.first_day, to: turn.last_day }.transform_values { |day| l(day, format: :session) }
  end

  def month_turn_averages(period)
    { turns: period.turns, others: period.others }.transform_values { |sessions| month_turn_average(sessions.average) }
  end
end
