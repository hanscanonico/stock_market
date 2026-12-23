# frozen_string_literal: true

# How often a market was higher some sessions after each kind of cross of an indicator, beside any day.
module CrossOutcomes
  include ArticleDataQueries

  SESSIONS = 20
  FROM = Date.new(1990, 1, 1)

  Bar = Data.define(:date, :high, :low, :close)
  Share = Data.define(:cases, :percent)
  # +crosses+ holds one share per kind of cross, in the order of the table's columns.
  Result = Data.define(:as_of, :series, :since, :crosses, :any)

  def initialize(symbol:)
    @symbol = symbol
  end

  def call
    asset = find_assets([@symbol]).first
    cached("cross_outcomes", [asset], self.class.name) { compute(asset) } if asset
  end

  private

  def compute(asset)
    bars = bars_since_last_hole(asset)
    lines = indicator_lines(bars)
    rises = bars.each_cons(SESSIONS + 1).map { |window| window.last.close > window.first.close }
    days = rises.each_index.select { |day| lines.values.first[day] }
    crosses = crossing_days(days, **lines)
    return if crosses.values.any?(&:empty?)

    Result.new(as_of: bars.last.date, series: series_for(asset), since: bars.first.date.year,
               crosses: crosses.transform_values { |on| share(rises, on) }, any: share(rises, days))
  end

  def bars_since_last_hole(asset)
    rows = asset.asset_values.where(date: FROM..).order(:date).pluck(:date, :high, :low, :close)
    contiguous_segments(rows).last.to_a.map { |row| Bar.new(*row) }
  end

  def rises_above(level, line, days) = days.each_cons(2).filter_map { |a, b| b if line[a] <= level && line[b] > level }

  def falls_below(level, line, days) = days.each_cons(2).filter_map { |a, b| b if line[a] >= level && line[b] < level }

  def share(rises, days)
    Share.new(cases: days.size, percent: days.count { |day| rises[day] } * 100.0 / days.size)
  end
end
