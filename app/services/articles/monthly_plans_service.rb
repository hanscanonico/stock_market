# frozen_string_literal: true

module Articles
  # The same monthly plan in each asset that is still quoted, valued at its own last close as the simulation does.
  class MonthlyPlansService
    include Callable
    include ArticleDataQueries

    def initialize(symbols:, amount:, start_date:)
      @symbols = symbols
      @plan = { amount: amount, start_dates: [start_date] }
    end

    def call
      quoted = find_assets(@symbols).select(&:recently_priced?)
      quoted.filter_map { DcaScenariosService.call(symbol: it.symbol, **@plan) }
    end
  end
end
