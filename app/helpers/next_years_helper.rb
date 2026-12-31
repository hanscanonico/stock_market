# frozen_string_literal: true

module NextYearsHelper
  def next_year_facts(index)
    [next_year_watched_text(index), next_year_kind_text(index),
     next_year_run_text(index), next_year_current_text(index)].compact
  end

  def next_year_group_name(group)
    group.key.is_a?(Integer) ? next_year_run_name(group.key) : t("next_years.kinds.#{group.key}")
  end

  def next_years_chart_words(index)
    changes = index.chart.values
    { title: t("next_years.chart.title"), label: t("next_years.chart.label", name: index.name),
      series: %w[next_year change].map { t("next_years.columns.#{it}") },
      keys: %w[next that].map { t("next_years.chart.#{it}") },
      rows: changes.map { |year, figures| [year, *figures.map { article_percent(it) }] },
      short_names: [t("next_years.chart.best"), *([nil] * (changes.size - 2)), t("next_years.chart.worst")] }
  end

  # The asterisk is explained under the table.
  def next_year_change_cell(year)
    text = article_percent(year&.change)
    tag.td(year&.ytd ? "#{text}*" : text, class: article_change_class(year&.change))
  end

  private

  def next_year_run_name(run)
    longest = NextYears::Year::RUNS.minmax.include?(run)
    t("next_years.runs.#{run.positive? ? 'gains' : 'falls'}.#{longest ? 'longest' : 'exact'}", count: run.abs)
  end

  def next_year_watched_text(index)
    next_year_change_text(index, index.watched)
  end

  def next_year_current_text(index)
    next_year_change_text(index, index.current) if index.current && index.current != index.watched
  end

  def next_year_change_text(index, year)
    t("next_years.facts.#{year.ytd ? 'so_far' : 'full'}_html",
      year: year.year, change: article_percent(year.change), date: l(index.last_date, format: :session))
  end

  def next_year_kind_text(index)
    group = index.like_watched
    return if group.nil?

    any = index.any_year
    t("next_years.facts.kind", kind: t("next_years.kinds_in_text.#{group.key}"), rises: group.rises, total: group.total,
                               any_rises: any.rises, any_total: any.total)
  end

  def next_year_run_text(index)
    run = index.watched.run
    group = index.run_like_watched
    return if group.nil? || run.abs < 2

    t("next_years.facts.run.#{run.positive? ? 'gains' : 'falls'}.#{index.watched.ytd ? 'so_far' : 'full'}",
      year: index.watched.year, count: run.abs, ordinal: run.abs.ordinalize, group: next_year_run_name(group.key),
      rises: group.rises, total: group.total)
  end
end
