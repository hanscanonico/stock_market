# frozen_string_literal: true

module Markets
  # Carries the markets of a year under way from their last closes to the current prices.
  class PricesNow
    def initialize(groups:, period:)
      @closes = groups
      symbols = groups.flat_map(&:rows).map(&:symbol)
      assets = Asset.where(symbol: symbols).index_by(&:symbol)
      @list = LiveQuotes::PriceList.new(assets.values_at(*symbols).compact, extended_hours: false)
      # A coin already trades in the next year while this one waits for its last closes.
      @prices = @list.prices.select { |live| period.cover?(live.date) }.index_by { |live| live.asset.symbol }
    end

    delegate :stale_symbols, :next_update, to: :@list

    def price_of(symbol) = @prices[symbol]
    def groups = @groups ||= @closes.map { |group| group.with(rows: ranked(group.key, group.rows.map { carried(it) })) }

    # With a price on its way for one of them, the page keeps the figures it shows until it comes.
    def known?(symbols) = (symbols & @list.symbols).difference(known_symbols).empty?

    private

    def known_symbols = @known_symbols ||= @list.known_prices.map { |live| live.asset.symbol }

    def carried(row)
      live = price_of(row.symbol)
      live&.price ? row.with(close: live.price.to_f, change: live.carry(row.change)) : row
    end

    def ranked(key, rows) = key == :yields ? rows : rows.sort_by { |row| -row.change }
  end
end
