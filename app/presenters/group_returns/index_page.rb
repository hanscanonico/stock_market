# frozen_string_literal: true

module GroupReturns
  # A list of assets ranked by return. A page names its list with `members`: SYMBOLS and CHECKED_ON.
  class IndexPage
    include Assets::NameLines
    include LiveQuotes::ListedRows

    # Decimals shown for each period: over many years a tenth of a percent says nothing.
    PRECISIONS = { year_to_date: 1, year: 1, five_years: 0, ten_years: 0 }.freeze
    PERIODS = Assets::GroupReturnsService::PERIODS.keys

    attr_reader :period

    def self.build(period: nil, **)
      new(period: PERIODS.find { |known| known.to_s == period } || PERIODS.first, **)
    end

    delegate :session_date, to: :result
    delegate :complete?, :leaves_rows?, to: :now

    def initialize(period:)
      @period = period
    end

    def year = (session_date || Date.current).year
    def checked_on = members::CHECKED_ON
    def missing_count = symbols.size - member_rows.size

    # The current prices, for a page that follows them.
    def now = nil

    def rows = ranked(member_rows)

    def prices = prices_of(rows)

    def compared = changes.size

    # Whether the sentence above the table has something to say.
    def summary? = compared.positive?

    def median = Median.of(changes)

    private

    # Best first over the chosen period, then the assets without a price at its start.
    def ranked(rows)
      rows.sort_by { |row| [row.returns[period] ? 0 : 1, -(row.returns[period] || 0), row.name] }
    end

    def symbols = members::SYMBOLS
    def changes = @changes ||= member_rows.filter_map { |row| row.returns[period] }
    def member_rows = priced_rows
    def priced_rows = result.rows

    def result
      @result ||= Assets::GroupReturnsService.call(symbols: symbols)
    end
  end
end
