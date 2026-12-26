# frozen_string_literal: true

module GroupReturns
  # For a page whose returns carry on from the last closes to the current prices. It names its GROUP in their address.
  module CurrentPrices
    def group = self.class::GROUP

    def now
      return @now if defined?(@now)

      @now = PricesNow.build(rows: followed_rows, session_date: session_date)
    end

    # In the order of the last closes, so that no row moves under a reader's eyes as prices come.
    def rows
      @rows ||= begin
        order = ranked(result.rows).map(&:symbol)
        member_rows.sort_by { |row| order.index(row.symbol) }
      end
    end

    # What a refresh can replace.
    def known_rows = rows.select { |row| now.known?(row.symbol) }
    def summary_known? = summary? && now.complete?

    private

    # The first ones come first, if they are too many to follow them all.
    def followed_rows = ranked(result.rows)
    def priced_rows = @priced_rows ||= now ? result.rows.map { |row| now.carried(row) } : super
  end
end
