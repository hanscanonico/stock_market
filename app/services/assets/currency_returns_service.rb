# frozen_string_literal: true

module Assets
  # The most traded US stocks and what they returned in another currency, beside their return in dollars.
  class CurrencyReturnsService
    include Callable
    include CachedUntilStockSync

    # Labels of ReturnsStripService::WINDOWS.
    PERIODS = { year_to_date: "YTD", year: "1Y", five_years: "5Y" }.freeze
    MOST = 100
    TRADED_OVER = 91

    Return = Data.define(:converted, :dollars)
    Row = Data.define(:symbol, :name, :price, :returns)
    Result = Data.define(:session_date, :rate, :dollar_changes, :rows)

    def initialize(currency:, today: Date.current)
      @currency = currency
      @today = today
    end

    def call
      cache_until_stock_sync("currency_returns", @today, @currency) do
        Result.new(session_date: session.date, rate: rate, rows: rate ? stocks.map { |stock| row(stock) } : [],
                   dollar_changes: starts.transform_values { |start| percent(start.rate, rate) })
      end
    end

    private

    Start = Data.define(:rate, :closes)

    def session = @session ||= UsSession.new
    def rate = @rate ||= session.date && rate_on(session.date)
    def rate_on(date) = Currencies::ConverterService.rate_on(from: "USD", to: @currency, on: date)

    def stocks
      @stocks ||= begin
        by_id = session.stocks.index_by(&:id)
        Value.where(asset_id: by_id.keys, date: (session.date - TRADED_OVER)..session.date)
             .group(:asset_id).order(Arel.sql("SUM(close::float8 * volume) DESC"), :asset_id)
             .limit(MOST).pluck(:asset_id).map { by_id[it] }
      end
    end

    def starts
      @starts ||= session.date ? PERIODS.transform_values { |label| start_of(label) } : {}
    end

    def start_of(label)
      window = ReturnsStripService::WINDOWS.find { |candidate| candidate[:label] == label }
      date = ReturnsStripService.start_of(window, today: @today, session: session.date)
      closes = Value.where(asset_id: stocks.map(&:id), date: (date - PerformersService::MAX_START_AGE)..date)
      # The rate of the stocks' own last session: some currency pairs carry weekend dates.
      last_session = closes.maximum(:date)
      Start.new(rate: last_session && rate_on(last_session),
                closes: Value.closes_at(date, asset_ids: stocks.map(&:id), max_age: PerformersService::MAX_START_AGE))
    end

    def row(stock)
      Row.new(symbol: stock.symbol, name: stock.processed_name, price: stock.current_price * rate,
              returns: starts.transform_values { |start| returned(stock, start) })
    end

    def returned(stock, start)
      first = start.closes[stock.id]
      return unless first&.positive? && start.rate

      Return.new(converted: percent(first * start.rate, stock.current_price * rate),
                 dollars: percent(first, stock.current_price))
    end

    def percent(first, last) = first && last && PriceChange.new(first_price: first, last_price: last).percent_change
  end
end
