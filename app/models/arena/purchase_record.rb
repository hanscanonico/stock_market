# frozen_string_literal: true

module Arena
  # Everything some agents bought, added up, from the rows of PurchaseOutcomesService.
  class PurchaseRecord
    attr_reader :rows

    def initialize(rows)
      @rows = rows
    end

    def bought = rows.sum(&:bought)
    def measured = rows.sum(&:measured)
    def beat = rows.sum(&:beat)
    def beat_pct = (beat * 100.0 / measured if measured.positive?)
    def change = average(:change)
    def benchmark = average(:benchmark)
    def since = rows.map(&:since).min

    private

    def average(figure)
      return if measured.zero?

      rows.select { |row| row.measured.positive? }.sum { |row| row.public_send(figure) * row.measured } / measured
    end
  end
end
