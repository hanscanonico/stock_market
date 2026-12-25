# frozen_string_literal: true

module StatisticsHelper
  def statistics_line(key, path, indexes, &)
    label = tag.th(link_to(t("statistics.lines.#{key}"), path), scope: "row")
    tag.tr(safe_join([label, *indexes.map(&)]))
  end

  # The histories start in different years: the block gives the start of this group's.
  def statistics_group(key, indexes)
    starts = indexes.map { |index| tag.td(since_year(yield(index)), class: "text-muted") }
    tag.tr(safe_join([tag.th(t("statistics.groups.#{key}"), scope: "rowgroup"), *starts]))
  end

  def since_year(date) = date ? t("statistics.since", year: date.year) : "—"

  def record_gap_cell(standing)
    change_cell(standing.from_record) { statistic_date(standing.record.date, :day) }
  end

  # An unchanged close ends a run without starting one.
  def current_run_cell(standing)
    run = standing.current_run
    return statistic_cell(t("statistics.unchanged")) if run.nil?

    count = t("statistics.#{run.rising? ? 'rises' : 'falls'}", count: run.length)
    up_to = statistic_date(run.last_date, :day) if run.last_date != standing.last_date
    statistic_cell(count) { [article_gap(run.change), up_to].compact.join(" ") }
  end

  def year_to_date_cell(so_far) = change_cell(so_far&.change) { so_far.date.year }
  def volatility_cell(volatility) = statistic_cell(volatility && article_percent(volatility, signed: false))
  def extreme_cell(move, period) = change_cell(move&.change) { statistic_date(move.date, period) }

  def longest_run_cell(run)
    statistic_cell(run && t("statistics.days", count: run.length)) { statistic_date(run.last_date, :day) }
  end

  def bear_markets_cell(result)
    statistic_cell(result&.bear_markets&.size) { since_year(result.first_date) }
  end

  def average_month_cell(months, side)
    month = months&.public_send(side)
    average = months.average(month) if month
    statistic_cell(month && calendar_month_name(month), change: average) { article_percent(average) }
  end

  def ten_years_cell(holding_periods)
    row = holding_periods&.headline
    statistic_cell(row && whole_percent(100 - row.loss_share)) { since_year(holding_periods.result.first_month) }
  end

  def statistic_date(date, period) = l(date, format: t("statistics.dates.#{period}"))

  def change_cell(change, &) = statistic_cell(change && article_gap(change), change: change, &)

  # The block gives the note under the figure, which a missing figure goes without.
  def statistic_cell(figure, change: nil)
    return tag.td("—") if figure.nil?

    note = tag.span(yield, class: "period-table-note") if block_given?
    tag.td(safe_join([tag.span(figure, class: article_change_class(change)), note].compact, " "))
  end
end
