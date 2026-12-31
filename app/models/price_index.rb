# frozen_string_literal: true

# The stored months of the consumer price index that measures the inflation of one currency (ADR 0052).
class PriceIndex
  # CPI-U, all items, US city average, not seasonally adjusted: the series that the BLS headlines.
  SERIES = { "USD" => "CUUR0000SA0" }.freeze

  # Kept by each process until a month is added or changed: a live simulation asks for it at each price.
  LOADED = Concurrent::Map.new

  # Nil for a currency without an index, or before its first month is stored.
  def self.for(currency)
    series_id = SERIES[currency] or return
    months = ConsumerPrice.where(series_id: series_id)
    stamp = months.pick(Arel.sql("COUNT(*), MAX(month), SUM(level), MAX(updated_at)"))
    return if stamp.first.zero?

    loaded_stamp, index = LOADED[series_id]
    return index if loaded_stamp == stamp

    levels = months.order(:month).pluck(:month, :level).to_h { |month, level| [month, level.to_f] }
    new(levels, read_on: stamp.last.to_date, fingerprint: stamp.join("/")).tap { LOADED[series_id] = [stamp, it] }
  end

  attr_reader :read_on, :fingerprint, :skipped_months

  def initialize(levels, read_on:, fingerprint: nil)
    @levels = levels
    @read_on = read_on
    @fingerprint = fingerprint
    @skipped_months = Enumerator.produce(first_month, &:next_month).take_while { it <= last_month }
                                .reject { @levels.key?(it) }
  end

  def first_month = @levels.keys.first
  def last_month = @levels.keys.last

  # Nil outside the months published. A month the office never published takes the level of the one before.
  def level(date)
    month = date.beginning_of_month
    return unless month.between?(first_month, last_month)

    month = month.prev_month until @levels.key?(month)
    @levels[month]
  end
end
