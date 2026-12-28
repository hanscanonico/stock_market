# frozen_string_literal: true

module ColumnChartsHelper
  # What to read on each column: its name, then its figures as the table writes them.
  def column_texts(series:, rows:)
    rows.map { |name, *figures| [name, *series.zip(figures).map { it.join(" ") }].join(" · ") }
  end

  # Of each column: % across the chart, and its text.
  def column_readings(chart, texts) = chart.middles.zip(texts).map { |middle, text| [middle, 0, text] }

  # A column without a short name stays without one.
  def column_names(chart, short_names) = short_names.zip(chart.middles).select(&:first)

  def decade_names(years) = years.map { |year| year if (year % 10).zero? }
end
