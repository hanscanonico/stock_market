# frozen_string_literal: true

module PresidentialCycles
  class IndexPage
    STUDY = "presidential_cycles"
    SYMBOL = "^GSPC"
    # The year after the first presidential election in our prices, and the first year of a term.
    FIRST_YEAR = 1929
    POSITIONS = (1..4)
    RECENT_TERMS = 10

    Line = Data.define(:position, :all_terms, :recent_terms)
    Term = Data.define(:first_year, :changes) do
      def last_year = first_year + POSITIONS.last - 1
    end

    Index = Data.define(:symbol, :year, :change, :last_date) do
      def so_far(live)
        return unless change

        LiveQuotes::PeriodSoFar.new(change: change, as_of: last_date, last_day: Date.new(year, 12, 31), live: live)
      end
    end

    def self.build(...) = new(...)

    def initialize(today: Date.current)
      @today = today
    end

    delegate :year, to: :@today

    def last_date = returns&.as_of
    def position_of(year) = ((year - FIRST_YEAR) % POSITIONS.last) + 1
    def first_year_of(year) = year - position_of(year) + 1
    def indexes = returns ? [Index.new(symbol: SYMBOL, year: year, change: change_so_far, last_date: last_date)] : []

    def lines
      by_position = finished.group_by { |row| position_of(row.year) }
      POSITIONS.map { |position| line(position, by_position.fetch(position, [])) }
    end

    def any_year = line(nil, finished)

    def best(period)
      averages = lines.index_with { |line| line.public_send(period).average }.compact
      averages.max_by(&:last)&.first
    end

    def terms
      finished.group_by { |row| first_year_of(row.year) }.sort.reverse.map do |first_year, rows|
        Term.new(first_year: first_year, changes: rows.to_h { |row| [position_of(row.year), row.change] })
      end
    end

    private

    def change_so_far = returns.rows.find { |row| row.year == year }&.change
    def finished = returns.full_years

    def line(position, rows)
      recent = rows.select { |row| recent_years.cover?(row.year) }
      Line.new(position: position, all_terms: summary(rows), recent_terms: summary(recent))
    end

    def summary(rows) = ChangeSummary.of(rows.map(&:change))

    # Full terms only, so that each of the four years counts as many cases.
    def recent_years
      following = first_year_of(finished.last.year + 1)
      (following - (RECENT_TERMS * POSITIONS.last))...following
    end

    def returns
      return @returns if defined?(@returns)

      @returns = Articles::CalendarReturnsService.call(symbol: SYMBOL, from_year: FIRST_YEAR)
    end
  end
end
