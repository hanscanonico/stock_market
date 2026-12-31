# frozen_string_literal: true

# The stored months of the consumer price index that measures the inflation of one currency (ADR 0052).
class PriceIndex
  # CPI-U, all items, US city average, not seasonally adjusted: the series that the BLS headlines.
  SERIES = { "USD" => "CUUR0000SA0" }.freeze

  # Nil for a currency without an index, or before its first month is stored.
  def self.for(currency)
    series_id = SERIES[currency] or return
    rows = ConsumerPrice.where(series_id: series_id).order(:month).pluck(:month, :level, :updated_at)
    new(rows.to_h { |month, level, _| [month, level.to_f] }, read_on: rows.map(&:last).max.to_date) if rows.any?
  end

  attr_reader :read_on

  def initialize(levels, read_on:)
    @levels = levels
    @read_on = read_on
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

  def skipped_months
    @skipped_months ||= Enumerator.produce(first_month, &:next_month).take_while { it <= last_month }
                                  .reject { @levels.key?(it) }
  end

  def fingerprint = @fingerprint ||= Digest::SHA256.hexdigest(@levels.to_a.inspect)
end
