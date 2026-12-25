# frozen_string_literal: true

module GroupReturns
  # Carries the returns of a group from its last closes to the current prices.
  class PricesNow
    # +session_date+ is that of the rows' closes, which a stock can have left behind before the others.
    def initialize(rows:, session_date:)
      @list = LiveQuotes::PriceList.new(Asset.where(symbol: rows.map(&:symbol)).to_a, extended_hours: false)
      newer = @list.prices.select { |live| live.quoted? ? live.ahead_of_closes? : live.date > session_date }
      @prices = newer.index_by { |live| live.asset.symbol }
    end

    delegate :stale_symbols, :next_update, to: :@list

    # Nil for an asset that stays on its last close.
    def price_of(symbol) = @prices[symbol]

    # Whether the newest prices are all of one day, or all stay on the last closes.
    def same_day? = @list.symbols.map { |symbol| price_of(symbol)&.date }.uniq.size < 2

    def carried(row)
      return row unless (price = price_of(row.symbol)&.price&.to_f)

      growth = price / row.price
      row.with(price: price, returns: row.returns.transform_values do |change|
        ((100 + change) * growth) - 100 if change
      end)
    end

    # With a price on its way, the page keeps the figures it shows until it comes.
    def known?(symbol) = known_symbols.include?(symbol)
    def complete? = known_symbols.size == @list.symbols.size

    private

    def known_symbols = @known_symbols ||= @list.known_prices.map { |live| live.asset.symbol }
  end
end
