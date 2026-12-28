# frozen_string_literal: true

module ColumnChartsHelper
  # Of each column: % across the chart, and what to read there. +rows+ gives its name, then its figures as the table
  # writes them.
  def column_chart_readings(chart, series:, rows:)
    chart.columns.zip(rows).map do |column, (name, *figures)|
      [column.middle, 0, [name, *series.zip(figures).map { it.join(" ") }].join(" · ")]
    end
  end

  # A column without a short name stays without one.
  def column_chart_names(chart, short_names)
    short_names.zip(chart.columns.map(&:middle)).select(&:first)
  end
end
