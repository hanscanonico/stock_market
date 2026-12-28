# frozen_string_literal: true

module Articles
  # The same monthly plan in a guide's asset, then in those beside it, each valued at its own last close as the
  # simulation does. Empty without the first, and without any asset that is no longer quoted.
  class MonthlyPlansService
    include Callable

    def initialize(symbols:, amount:, start_date:)
      @symbols = symbols
      @plan = { amount: amount, start_dates: [start_date] }
    end

    def call
      plans = @symbols.map { plan(it) }
      plans.first ? plans.compact : []
    end

    private

    def plan(symbol)
      DcaScenariosService.call(symbol: symbol, **@plan) if Asset.recently_priced.exists?(symbol: symbol)
    end
  end
end
