# frozen_string_literal: true

module Articles
  # The same monthly plan in each asset, valued at the last close that they all have.
  class MonthlyPlansService
    include Callable
    include ArticleDataQueries

    def initialize(symbols:, amount:, start_date:)
      @symbols = symbols
      @plan = { amount: amount, start_dates: [start_date] }
    end

    def call
      assets = find_assets(@symbols)
      end_date = assets.filter_map { latest_close(it)&.first }.min
      assets.filter_map { DcaScenariosService.call(symbol: it.symbol, end_date: end_date, **@plan) }
    end
  end
end
