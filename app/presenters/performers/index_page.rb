# frozen_string_literal: true

module Performers
  class IndexPage
    def self.build
      new
    end

    delegate :session_date, to: :result

    def finished_years = Assets::PeriodPerformersService.years.reverse
    def months = @months ||= Assets::PeriodPerformersService.months
    def quarters = @quarters ||= Assets::PeriodPerformersService.quarters
    def year = (session_date || Date.current).year

    # The stocks and the order of the last closes, so that no row moves under a reader's eyes as prices come.
    def periods
      @periods ||= now ? compared_periods.map { |period| carried(period) } : compared_periods
    end

    # Nil if the page stays on the last closes.
    def now
      return @now if defined?(@now)

      @now = GroupReturns::PricesNow.build(rows: ranked, session_date: session_date)
    end

    def common_close(stocks) = now ? now.common_close(stocks) : session_date

    private

    def result
      @result ||= Assets::PerformersService.call
    end

    def compared_periods
      @compared_periods ||= result.periods.reject { |period| period.compared.zero? }
    end

    def ranked = compared_periods.flat_map { |period| period.best + period.worst }

    def carried(period)
      period.with(best: at_current_prices(period.best), worst: at_current_prices(period.worst))
    end

    def at_current_prices(stocks)
      stocks.map do |stock|
        stock.with(price: now.price_now(stock), change_percent: now.return_now(stock, stock.change_percent))
      end
    end
  end
end
