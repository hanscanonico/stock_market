# frozen_string_literal: true

module Assets
  # What each stock of a group returned over several periods, up to the newest session they have all closed.
  class GroupReturnsService
    include Callable

    STRIP_ANCHORS = ReturnsStripService::WINDOWS.to_h { |window| window.values_at(:label, :anchor) }.freeze
    PERIODS = { year_to_date: STRIP_ANCHORS.fetch("YTD"), year: STRIP_ANCHORS.fetch("1Y"),
                five_years: STRIP_ANCHORS.fetch("5Y"), ten_years: STRIP_ANCHORS.fetch("10Y") }.freeze
    MAX_START_AGE = PerformersService::MAX_START_AGE

    Row = Data.define(:symbol, :name, :price, :currency, :returns)
    Result = Data.define(:session_date, :rows)

    def initialize(symbols:, periods: PERIODS.keys, today: Date.current)
      @session = GroupSession.new(symbols)
      @periods = periods
      @today = today
    end

    def call
      Result.new(session_date: session_date, rows: stocks.filter_map { |stock| row(stock) if last_closes[stock.id] })
    end

    private

    def stocks = @session.stocks
    def session_date = @session.date

    def row(stock)
      price = last_closes[stock.id]
      Row.new(symbol: stock.symbol, name: stock.processed_name, price: price, currency: stock.currency,
              returns: starts.transform_values { |closes| change(closes[stock.id], price) })
    end

    def change(first, last)
      PriceChange.new(first_price: first, last_price: last).percent_change if first&.positive?
    end

    def last_closes = closes[session_date]
    def starts = @starts ||= start_dates.transform_values { |date| closes[date] }

    def start_dates
      @start_dates ||= PERIODS.slice(*@periods).to_h { |period, anchor| [period, anchor.call(base_date(period))] }
    end

    # In the first days of January the newest session is still last year's.
    def base_date(period) = period == :year_to_date ? session_date : @today

    def closes
      @closes ||= Value.closes_at_each([session_date, *start_dates.values],
                                       asset_ids: stocks.map(&:id), max_age: MAX_START_AGE)
    end
  end
end
