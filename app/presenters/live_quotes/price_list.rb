# frozen_string_literal: true

module LiveQuotes
  # The newest prices of several assets, read and asked for together. Those after MOST keep their daily close.
  class PriceList
    MOST = 40
    # Seconds. A list costs the source up to two requests.
    WHILE_TRADING = 30

    attr_reader :prices, :symbols, :extended_hours, :drawn, :compared, :yearly

    # The day that more than half of the prices of a table closed on, for its header to give it once.
    def self.common_day(days)
      day, count = days.compact.tally.max_by(&:last)
      day if count.to_i > days.size / 2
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

    def common_close
      return @common_close if defined?(@common_close)

      @common_close = self.class.common_day(prices.map(&:closed_on))
    end

    def stale_symbols = followed.select { it.stale? || (day_followed? && it.undrawn?) }.map { it.asset.symbol }
    def undrawn? = day_followed? && followed.any?(&:undrawn?)

    # While a quote is on its way, rows without one are left out: the page keeps what it shows until it comes.
    def known_prices
      awaited, known = followed.partition(&:quote_awaited?)
      Board.expected?(*awaited.map { |price| price.asset.symbol }) ? known : followed
    end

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
