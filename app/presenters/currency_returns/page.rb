# frozen_string_literal: true

module CurrencyReturns
  # The most traded US stocks for someone whose money is in another currency.
  class Page
    CURRENCIES = { "euros" => "EUR", "pounds" => "GBP", "canadian-dollars" => "CAD",
                   "australian-dollars" => "AUD", "swiss-francs" => "CHF", "rupees" => "INR" }.freeze
    PERIODS = Assets::CurrencyReturnsService::PERIODS.keys
    PRECISIONS = GroupReturns::IndexPage::PRECISIONS

    attr_reader :currency, :period

    delegate :session_date, :rate, to: :result

    def self.build(currency:, period: nil)
      raise ActiveRecord::RecordNotFound unless CURRENCIES.key?(currency)

      new(currency: currency, period: PERIODS.find { |known| known.to_s == period } || PERIODS.first)
    end

    def initialize(currency:, period:)
      @currency = currency
      @period = period
    end

    def code = CURRENCIES.fetch(currency)
    def chosen_period = (period unless period == PERIODS.first)
    def year = (session_date || Date.current).year

    # In the order of the last closes, so that no row moves under a reader's eyes as prices come.
    def rows = @rows ||= now ? ranked.map { |row| now.carried(row) } : ranked
    def common_close = now ? now.common_close(rows) : session_date

    def now
      return @now if defined?(@now)

      @now = PricesNow.build(rows: ranked, currency: code, closing_rate: rate, session_date: session_date)
    end

    # Rates move at night, while every stock still stands at its close and at the rate of that day.
    def current_rate = (now.quoted_rate if now && ranked.any? { |row| now.price_of(row.symbol) })

    def compared = changes.size
    def median = Median.of(changes.map(&:converted))
    def dollar_median = Median.of(changes.map(&:dollars))
    def dollar_change = result.dollar_changes[period]
    def dollar_direction = { 0 => :steady, 1 => :gained, -1 => :lost }.fetch(shown(dollar_change) <=> 0)

    # The stocks whose return changes sign because of the dollar, counted on the figures as shown.
    def turned
      sign = shown(dollar_change) <=> 0
      changes.count { |change| (shown(change.converted) <=> 0) == sign && (shown(change.dollars) <=> 0) == -sign }
    end

    private

    def result = @result ||= Assets::CurrencyReturnsService.call(currency: code)

    # Best first over the chosen period, then the stocks without a price at its start.
    def ranked
      @ranked ||= result.rows.sort_by { |row| row.returns[period] ? [0, -row.returns[period].converted] : [1, 0] }
    end

    def changes = @changes ||= result.rows.filter_map { |row| row.returns[period] }
    def shown(change) = change.round(PRECISIONS.fetch(period))
  end
end
