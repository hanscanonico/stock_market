# frozen_string_literal: true

module SuperBowls
  class IndexPage
    STUDY = "super_bowls"
    SYMBOL = "^GSPC"
    RECENT_YEARS = 20

    Year = Data.define(:winner, :change, :ytd) do
      delegate :year, :team, :conference, to: :winner

      def full? = !change.nil? && !ytd
      def rose? = change.positive?
      def right?(side = conference) = rose? == (side == :nfc)
    end

    Tally = Data.define(:years) do
      def total = years.size
      def rises = years.count(&:rose?)
      def right = years.count(&:right?)
      def right_at_first = years.count { |year| year.right?(year.winner.first_conference) }
      def rise_share = (rises * 100.0 / total if total.positive?)
      def average = (years.sum(&:change) / total if total.positive?)
    end

    def self.build = new

    def last_date = returns&.as_of
    def famous_patterns = FamousPatterns::IndexPage.outcomes_on("super_bowls")

    # Newest first.
    def years
      @years ||= SuperBowlWinners::ALL.reverse.map do |winner|
        row = rows[winner.year]
        Year.new(winner: winner, change: row&.change, ytd: row&.ytd)
      end
    end

    def current = years.find(&:ytd)

    def indexes
      return [] unless current

      [LiveQuotes::IndexYear.new(symbol: SYMBOL, year: current.year, change: current.change, last_date: last_date)]
    end

    def record = Tally.new(years: full_years)
    def recent = (Tally.new(years: full_years.first(RECENT_YEARS)) if full_years.size > RECENT_YEARS)

    def by_winner
      sides = full_years.group_by(&:conference)
      { nfc: Tally.new(years: sides.fetch(:nfc, [])), afc: Tally.new(years: sides.fetch(:afc, [])), all: record }
    end

    # The years of each conference side by side, each from the best to the worst.
    def chart
      ranked = by_winner.values_at(:nfc, :afc).flat_map { |tally| tally.years.sort_by { -it.change } }
      Charts::Columns.new(ranked.index_with { |year| [year.change] }) if ranked.many?
    end

    def next_game = (SuperBowlWinners::NEXT_GAME if Date.current <= SuperBowlWinners::NEXT_GAME)

    private

    def full_years = @full_years ||= years.select(&:full?)
    def rows = @rows ||= (returns&.rows || []).index_by(&:year)

    def returns
      return @returns if defined?(@returns)

      @returns = Articles::CalendarReturnsService.call(symbol: SYMBOL)
    end
  end
end
