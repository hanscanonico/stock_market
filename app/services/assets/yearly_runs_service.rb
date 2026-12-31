# frozen_string_literal: true

module Assets
  # How many finished years in a row each stock of a session has risen, dividends included, the longest runs first.
  class YearlyRunsService
    include Callable
    include CachedUntilStockSync

    # That of our oldest closes of stocks.
    FIRST_YEAR = 1962
    SPANS = [3, 5, 7, 10, 15].freeze
    # What came after runs of at least LONG years, over the last LOOKED_BACK years.
    LONG = 5
    LOOKED_BACK = 20

    Row = Data.define(:symbol, :name, :currency, :price, :years, :since, :weakest, :weakest_year, :so_far)
    # Of the +compared+ stocks listed for the last +years+ in full, those that rose in each of them.
    Span = Data.define(:years, :risen, :compared) do
      def share = risen.fdiv(compared) * 100
    end
    # The share of rising years, after a long run and in general.
    Sequel = Data.define(:first_year, :after_a_run, :usual)
    Result = Data.define(:last_year, :date, :rows, :spans, :sequel)

    def initialize(session:)
      @session = session
    end

    def call
      return if last_year.nil? || stocks.empty?

      cache_until_stock_sync("yearly_runs_at_session", @session.date, stocks.map(&:id).sort) do
        Result.new(last_year: last_year, date: @session.date, rows: rows, spans: spans, sequel: sequel)
      end
    end

    private

    def last_year = @last_year ||= @session.last_finished_year
    def stocks = @stocks ||= @session.stocks.to_a

    def rows
      stocks.filter_map { |stock| row(stock) }.sort_by { |row| [-row.years, row.name.downcase, row.symbol] }
    end

    def row(stock)
      years = run(stock.id)
      price = prices[stock.id]
      return if years.zero? || price.nil?

      since = last_year - years + 1
      weakest_year, weakest = changes_of(stock.id).slice(*since..last_year).min_by { |year, change| [change, year] }
      Row.new(symbol: stock.symbol, name: stock.processed_name, currency: stock.currency,
              price: price.to_f, years: years, since: since, weakest: weakest,
              weakest_year: weakest_year, so_far: so_far(stock.id, price))
    end

    def so_far(stock_id, price)
      change(closes.dig(stock_id, last_year), price) if @session.date.year > last_year
    end

    # A stock of a group can have left the session behind before the others.
    def prices
      @prices ||= Value.closes_at(@session.date, asset_ids: stocks.map(&:id), max_age: PerformersService::MAX_START_AGE)
    end

    def spans
      SPANS.map do |years|
        Span.new(years: years, risen: stocks.count { |stock| run(stock.id) >= years },
                 compared: stocks.count { |stock| years_back(stock.id) >= years })
      end
    end

    def sequel
      first_year = last_year - LOOKED_BACK + 1
      outcomes = stocks.flat_map do |stock|
        changes_of(stock.id).slice(*first_year..last_year).map do |year, change|
          [run(stock.id, to: year - 1) >= LONG, change.positive?]
        end
      end
      Sequel.new(first_year: first_year, usual: share_up(outcomes), after_a_run: share_up(outcomes.select(&:first)))
    end

    def share_up(outcomes)
      outcomes.count(&:last).fdiv(outcomes.size) * 100 if outcomes.any?
    end

    def run(stock_id, to: last_year) = back_from(to).take_while { |year| changes_of(stock_id)[year]&.positive? }.size
    def years_back(stock_id) = back_from(last_year).take_while { |year| changes_of(stock_id).key?(year) }.size
    def back_from(year) = year.downto(FIRST_YEAR)

    # { year => percent }, without the year in which a stock was listed.
    def changes_of(stock_id)
      @changes ||= closes.transform_values do |by_year|
        by_year.filter_map { |year, close| [year, change(by_year[year - 1], close)] if by_year[year - 1] }.to_h
      end
      @changes.fetch(stock_id, {})
    end

    def change(from, to) = ((to / from) - 1).to_f * 100

    def closes
      @closes ||= Value.where(asset_id: stocks.map(&:id), date: year_ends).where("close > 0").order(:date)
                       .pluck(:asset_id, :date, :close).group_by(&:first)
                       .transform_values { |bars| bars.to_h { |_id, date, close| [date.year, close] } }
    end

    # Both exchanges, New York and Paris, open on every year's last weekday.
    def year_ends = (FIRST_YEAR..last_year).map { |year| Date.new(year + 1).prev_weekday }
  end
end
