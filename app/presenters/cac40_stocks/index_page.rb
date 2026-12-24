# frozen_string_literal: true

module Cac40Stocks
  class IndexPage < GroupReturns::IndexPage
    def risen = changes.count(&:positive?)
    def months = @months ||= PeriodPage.months
    def quarters = @quarters ||= PeriodPage.quarters
    def years = @years ||= PeriodPage.years

    # Nil from January 1 to the first closes of the year: the returns stay as the last one ended.
    def now
      return @now if defined?(@now)

      followed = LiveQuotes::Board.enabled? && session_date&.year == Date.current.year
      @now = (GroupReturns::PricesNow.new(rows: result.rows, session_date: session_date) if followed)
    end

    # In the order of the last closes, so that no row moves under a reader's eyes as prices come.
    def rows = ranked(result.rows).map { |row| carried(row) }

    # What a refresh can replace.
    def known_rows = rows.select { |row| now.known?(row.symbol) }

    private

    def members = Cac40
    def member_rows = @member_rows ||= result.rows.map { |row| carried(row) }
    def carried(row) = now ? now.carried(row) : row
  end
end
