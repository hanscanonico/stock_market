# frozen_string_literal: true

module Markets
  # Carries the markets of a year, a quarter or a month under way from their last closes to the current prices.
  class PricesNow
    def initialize(groups:, period:)
      @closes = groups
      symbols = groups.flat_map(&:rows).map(&:symbol)
      assets = Asset.where(symbol: symbols).index_by(&:symbol)
      @list = LiveQuotes::PriceList.new(assets.values_at(*symbols).compact, extended_hours: false)
      # A coin already trades in the next period while this one waits for its last closes.
      newer = @list.prices.select { |live| live.ahead_of_closes? && period.cover?(live.date) }
      @prices = newer.index_by { |live| live.asset.symbol }
    end

    delegate :stale_symbols, :next_update, to: :@list

    # Nil for a market that stays on its last close.
    def price_of(symbol) = @prices[symbol]

    def groups
      @groups ||= @closes.map do |group|
        group.with(rows: ranked(group.key, group.rows.map { |row| carried(row, group.key) }))
      end
    end

    def common_close(group)
      days = group.rows.map { |row| (live = price_of(row.symbol)) ? live.closed_on : row.last_date }
      LiveQuotes::PriceList.shared_by_most(days)
    end

    def common_closes = groups.to_h { |group| [group.key, common_close(group)] }.compact

    # With a price on its way for one of them, the page keeps the figures it shows until it comes.
    def known?(symbols) = (symbols & @list.symbols).difference(known_symbols).empty?

    private

    def known_symbols = @known_symbols ||= @list.known_prices.map { |live| live.asset.symbol }

    # From the row's own close: a currency's newest stored price can be a lone weekend quote, which the year leaves out.
    def carried(row, key)
      return row unless (price = price_of(row.symbol)&.price&.to_f)
      return row.with(close: price, change: row.change + price - row.close) if key == :yields

      row.with(close: price, change: ((100 + row.change) * price / row.close) - 100)
    end

    def ranked(key, rows) = key == :yields ? rows : rows.sort_by { |row| -row.change }
  end
end
