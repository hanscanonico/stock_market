# frozen_string_literal: true

module Elections
  class IndexPage
    STUDY = "elections"
    SYMBOL = "^FCHI"
    AROUND = %i[before first_round between second_round].freeze
    AFTER = Assets::ElectionWindowsService::MONTHS_AFTER.index_by { |months| :"after_#{months}" }.freeze

    # +changes+ by year of election, in the order of +windows+; +any_day+ is blank where no base rate applies.
    Table = Data.define(:name, :windows, :changes, :any_day) do
      def rises(position) = known(position).count(&:positive?)
      def total(position) = known(position).size

      private

      def known(position) = changes.values.filter_map { |row| row[position] }
    end

    Index = Data.define(:symbol, :upcoming, :last_date) do
      def so_far(live)
        last_day = upcoming.election.first_round
        LiveQuotes::PeriodSoFar.new(change: upcoming.change, as_of: last_date, last_day: last_day, live: live)
      end
    end

    def self.build = new

    delegate :last_date, :upcoming, to: :result, allow_nil: true

    def indexes = upcoming ? [Index.new(symbol: SYMBOL, upcoming: upcoming, last_date: last_date)] : []

    def tables
      around = by_year { |row| AROUND.map { |window| row.public_send(window) } }
      after = by_year { |row| row.after.values_at(*AFTER.values) }
      [Table.new(name: :around, windows: AROUND, changes: around, any_day: []),
       Table.new(name: :after, windows: AFTER.keys, changes: after,
                 any_day: result.after_any_day.values_at(*AFTER.values))]
    end

    private

    def by_year(&) = result.rows.reverse.index_by(&:year).transform_values(&)

    def result
      return @result if defined?(@result)

      @result = Assets::ElectionWindowsService.call(symbol: SYMBOL, elections: FrenchPresidentialElections::ALL)
    end
  end
end
