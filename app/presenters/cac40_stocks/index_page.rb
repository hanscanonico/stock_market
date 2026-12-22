# frozen_string_literal: true

module Cac40Stocks
  class IndexPage
    PERIODS = Assets::GroupReturnsService::PERIODS.keys

    attr_reader :period

    def self.build(period: nil)
      new(period: PERIODS.find { |known| known.to_s == period } || PERIODS.first)
    end

    delegate :session_date, to: :result

    def initialize(period:)
      @period = period
    end

    def year = (session_date || Date.current).year
    def checked_on = Cac40::CHECKED_ON
    def missing_count = Cac40::SYMBOLS.size - result.rows.size

    # Best first over the chosen period, then the stocks without a price at its start.
    def rows
      result.rows.sort_by { |row| [row.returns[period] ? 0 : 1, -(row.returns[period] || 0), row.name] }
    end

    def compared = changes.size
    def risen = changes.count(&:positive?)

    def median
      middle = changes.sort[((compared - 1) / 2)..(compared / 2)]
      middle.sum / middle.size
    end

    private

    def changes = @changes ||= result.rows.filter_map { |row| row.returns[period] }

    def result
      @result ||= Assets::GroupReturnsService.call(symbols: Cac40::SYMBOLS)
    end
  end
end
