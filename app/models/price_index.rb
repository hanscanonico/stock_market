# frozen_string_literal: true

# The stored months of the consumer price index that measures the inflation of one currency (ADR 0052).
class PriceIndex
  # CPI-U, all items, US city average, not seasonally adjusted: the series that the BLS headlines.
  SERIES = { "USD" => "CUUR0000SA0" }.freeze
  # How far the newest month may lag the current one. On December 17, 2025, after the shutdown, it was September.
  RECENT_MONTHS = 4

  # Kept by each process until a month is added or changed: a live simulation asks for it at each price.
  LOADED = Concurrent::Map.new

  # Nil for a currency without an index, or while its months have a hole or stop too long ago, as in a first fill.
  def self.for(currency, today: Date.current)
    series_id = SERIES[currency] or return
    months = ConsumerPrice.where(series_id: series_id)
    stamp = months.pick(Arel.sql("COUNT(*), MIN(month), MAX(month), SUM(level), MAX(updated_at)"))
    return unless whole?(*stamp.first(3)) && stamp.third >= today.beginning_of_month << RECENT_MONTHS

    loaded_stamp, index = LOADED[series_id]
    return index if loaded_stamp == stamp

    load(months, read_on: stamp.last.to_date, fingerprint: stamp.join("/")).tap { LOADED[series_id] = [stamp, it] }
  end

  def self.whole?(count, first, last)
    count.positive? && count == ((last.year - first.year) * 12) + last.month - first.month + 1
  end

  def self.load(months, **)
    rows = months.order(:month).pluck(:month, :level)
    new(rows.filter_map { |month, level| [month, level.to_f] if level }.to_h,
        skipped_months: rows.filter_map { |month, level| month unless level }, **)
  end
  private_class_method :whole?, :load

  attr_reader :read_on, :fingerprint, :skipped_months

  # +skipped_months+ are those the office never published.
  def initialize(levels, read_on:, skipped_months: [], fingerprint: nil)
    @levels = levels
    @read_on = read_on
    @skipped_months = skipped_months
    @fingerprint = fingerprint
  end

  def first_month = @levels.keys.first
  def last_month = @levels.keys.last

  # Nil outside the months published. A month never published takes the level of the one before.
  def level(date)
    month = date.beginning_of_month
    return unless month.between?(first_month, last_month)

    month = month.prev_month until @levels.key?(month)
    @levels[month]
  end
end
