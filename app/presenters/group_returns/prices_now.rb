# frozen_string_literal: true

module GroupReturns
  # Carries the returns of a group from its last closes to the current prices.
  class PricesNow
    # Nil from January 1 to the first closes of the year: the returns stay as the last one ended.
    def self.build(rows:, session_date:)
      followed = LiveQuotes::Board.enabled? && session_date&.year == Date.current.year
      new(rows: rows, session_date: session_date) if followed
    end

    # The first +rows+ are those it follows, if they are many. +session_date+ is that of their closes, which a stock can
    # have left behind before the others.
    def initialize(rows:, session_date:)
      @session_date = session_date
      @assets = Asset.where(symbol: rows.map(&:symbol)).index_by(&:symbol)
      @list = LiveQuotes::PriceList.new(@assets.values_at(*rows.map(&:symbol).uniq).compact, extended_hours: false)
      newer = @list.prices.select { |live| live.quoted? ? live.ahead_of_closes? : live.date > session_date }
      @prices = newer.index_by { |live| live.asset.symbol }
    end

    delegate :stale_symbols, :next_update, to: :@list

    # Nil for an asset that stays on its last close.
    def price_of(symbol) = @prices[symbol]

    # The change of the day that the price is from: an asset may already have the close of a later one.
    def day_change(symbol)
      return price_of(symbol).change if price_of(symbol)

      asset = @assets[symbol]
      asset.daily_change if asset.current_price_date == @session_date
    end

    # The day that most of +rows+ closed on, those without a newer price at the last closes.
    def common_close(rows)
      days = rows.map { |row| (live = price_of(row.symbol)) ? live.closed_on : @session_date }
      LiveQuotes::PriceList.shared_by_most(days)
    end

    # Whether the newest prices are all of one day, or all stay on the last closes.
    def same_day? = @list.symbols.map { |symbol| price_of(symbol)&.date }.uniq.size < 2

    def carried(row)
      return row unless price_of(row.symbol)

      returns = row.returns.transform_values { |change| return_now(row, change) if change }
      row.with(price: price_now(row), returns: returns)
    end

    def price_now(row) = price_of(row.symbol)&.price&.to_f || row.price

    # +change+ ends at the close of the row.
    def return_now(row, change)
      price_of(row.symbol) ? ((100 + change) * (price_now(row) / row.price)) - 100 : change
    end

    # With a price on its way, the page keeps the figures it shows until it comes. An asset that isn't followed
    # goes back to its close: it may have been the day before.
    def known?(symbol) = known_symbols.include?(symbol) || @list.symbols.exclude?(symbol)
    def complete? = known_symbols.size == @list.symbols.size

    private

    def known_symbols = @known_symbols ||= @list.known_prices.map { |live| live.asset.symbol }
  end
end
