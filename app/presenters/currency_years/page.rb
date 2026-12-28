# frozen_string_literal: true

module CurrencyYears
  # The S&P 500 year by year for someone whose money isn't in US dollars.
  class Page
    CURRENCIES = CurrencyReturns::Page::CURRENCIES
    # With its dividends. During a session, the source only follows the index without them.
    INDEX = "^SP500TR"
    QUOTED_INDEX = "^GSPC"

    attr_reader :currency

    delegate :session_date, :average, to: :result

    def self.build(currency:)
      raise ActiveRecord::RecordNotFound unless CURRENCIES.key?(currency)

      new(currency)
    end

    def initialize(currency)
      @currency = currency
    end

    def code = CURRENCIES.fetch(currency)

    # Newest first, without the running one.
    def years = @years ||= result ? result.full_years.reverse : []

    def chart = Charts::Columns.new(years.reverse.to_h { [it.year, [it.converted, it.dollars]] })

    # On the figures as shown.
    def raised_by_dollar = years.count { |year| year.exchange.round(1).positive? }
    def lowered_by_dollar = years.count { |year| year.exchange.round(1).negative? }
    def widest_gap = years.max_by { |year| (year.converted - year.dollars).abs }

    # The return since January 1, at the current price and rate when we have them. Nil until the year's first close.
    def this_year = now ? now.carried(index).returns.fetch(:this_year) : running_year

    def now
      return @now if defined?(@now)

      @now = index && CurrencyReturns::PricesNow.build(rows: [index], currency: code, closing_rate: closing_rate,
                                                       session_date: session_date)
    end

    def live = now&.price_of(QUOTED_INDEX)
    def current_rate = now.quoted_rate

    private

    def result = @result ||= Articles::CurrencyYearsService.call(symbol: INDEX, currency: code)
    def running_year = result.rows.find(&:ytd)

    # The running year as a row of prices.
    def index
      return unless running_year && closing_rate && closing_price

      price = closing_price * closing_rate
      @index ||= Assets::CurrencyReturnsService::Row.new(symbol: QUOTED_INDEX, name: nil, price: price,
                                                         returns: { this_year: running_year })
    end

    def closing_rate
      @closing_rate ||= Currencies::ConverterService.rate_on(from: "USD", to: code, on: session_date)
    end

    def closing_price
      @closing_price ||= Assets::Value.joins(:asset).where(asset: { symbol: QUOTED_INDEX })
                                      .where(date: session_date).pick(:close)
    end
  end
end
