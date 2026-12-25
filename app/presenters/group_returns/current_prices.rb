# frozen_string_literal: true

module GroupReturns
  # For a page whose returns carry on from the last closes to the current prices. It names its GROUP in their address.
  module CurrentPrices
    def group = self.class::GROUP

    # Nil from January 1 to the first closes of the year: the returns stay as the last one ended.
    def now
      return @now if defined?(@now)

      followed = LiveQuotes::Board.enabled? && session_date&.year == Date.current.year
      @now = (PricesNow.new(rows: result.rows, session_date: session_date) if followed)
    end

    # In the order of the last closes, so that no row moves under a reader's eyes as prices come.
    def rows
      order = ranked(result.rows).map(&:symbol)
      member_rows.sort_by { |row| order.index(row.symbol) }
    end

    # What a refresh can replace.
    def known_rows = rows.select { |row| now.known?(row.symbol) }
    def summary_known? = summary? && now.complete?

    private

    def priced_rows = @priced_rows ||= now ? result.rows.map { |row| now.carried(row) } : super
  end
end
