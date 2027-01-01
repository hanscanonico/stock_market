# frozen_string_literal: true

module ColumnChartsHelper
  MOST_YEARS_BY_FIVE = 30

  # What to read on each column: its name, then its figures as the table writes them. A single figure needs no key: its
  # text is the legend.
  def column_texts(series:, rows:)
    return rows.map { |row| [row.join(" · ")] } unless series

    rows.map { |name, *figures| [name, *series.zip(figures).map { it.join(" ") }].join(" · ") }
  end

  # Of each column: % across the chart, and its text.
  def column_readings(chart, texts) = chart.middles.zip(texts).map { |middle, text| [middle, 0, text] }

  # A column without a short name stays without one.
  def column_names(chart, short_names) = short_names.zip(chart.middles).select(&:first)

  # Down from the last one, which always has its name.
  def every_other_name(names) = names.reverse.each_with_index.map { |name, index| name if index.even? }.reverse

  def end_names(columns, first, last) = [first, *([nil] * (columns.size - 2)), last]

  def year_names(years)
    step = years.size > MOST_YEARS_BY_FIVE ? 10 : 5
    years.map { |year| year if (year % step).zero? }
  end

  # Several columns a year: the first one carries its name.
  def first_of_each_year(dates)
    years = dates.map(&:year)
    names = years.uniq.zip(year_names(years.uniq)).to_h
    years.map { |year| names.delete(year) }
  end
end
