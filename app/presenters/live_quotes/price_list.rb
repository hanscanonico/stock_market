# frozen_string_literal: true

module LiveQuotes
  # The newest prices of several assets, read and asked for together. Those after MOST keep their daily close.
  class PriceList
    MOST = 40
    # Seconds. A list costs the source up to two requests.
    WHILE_TRADING = 30

    attr_reader :prices, :symbols, :extended_hours, :drawn, :compared, :yearly

    # What more than half of some prices have in common, for the page to give it once.
    def self.shared_by_most(values)
      value, count = values.compact.tally.max_by(&:last)
      value if count.to_i > values.size / 2
    end

    # Without +extended_hours+, for figures that only follow the session. With +drawn+ for rows that show their day,
    # +yearly+ for those that show their year, and +compared+ for a chart of the day of both.
    def initialize(assets, live: true, extended_hours: true, drawn: false, yearly: false, compared: false)
      @symbols = live ? assets.first(MOST).map(&:symbol) : []
      @extended_hours = extended_hours
      @drawn = drawn
      @yearly = yearly
      @compared = compared
      quotes = Board.read(symbols)
      @prices = assets.map do |asset|
        InstrumentPrice.new(asset: asset, quote: quotes[asset.symbol], extended_hours: extended_hours)
      end
    end

    delegate :any?, to: :prices

    def year_chart(price) = (year_charts.of(price) if yearly)

    def pair_chart = (@pair_chart ||= PairChart.new(prices) if compared && prices.size == 2)

    def price_of(asset) = prices.find { |price| price.asset == asset }

    def stale_symbols = followed.select { it.stale? || (day_followed? && it.undrawn?) }.map { it.asset.symbol }
    def undrawn? = day_followed? && followed.any?(&:undrawn?)

    # While a quote is on its way, rows without one are left out: the page keeps what it shows until it comes.
    def known_prices
      @known_prices ||= begin
        awaited, known = followed.partition(&:quote_awaited?)
        Board.expected?(*awaited.map { |price| price.asset.symbol }) ? known : followed
      end
    end

    def complete? = known_prices.size == followed.size

    # Whether its page may have more rows, which the answers leave as they are.
    def leaves_rows? = prices.size >= MOST

    def next_update
      return InstrumentPrice::WHEN_AWAITED if Board.expected?(*stale_symbols)

      followed.map(&:pace).min&.clamp(fastest..)
    end

    private

    def year_charts = @year_charts ||= YearCharts.new(prices.map(&:asset))
    def day_followed? = drawn || compared
    def fastest = WHILE_TRADING
    def followed = prices.first(symbols.size)
  end
end
