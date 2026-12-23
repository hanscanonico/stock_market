# frozen_string_literal: true

module Cac40Stocks
  class MonthPage < GroupReturns::MonthPage
    MEMBERS = Cac40
    INDEX = "^FCHI"
    # The index leaves dividends out; this fund, which tracks it, takes them in like the stocks.
    INDEX_FUND = HoldingPeriods::IndexPage::CAC40_FUND
    BENCHMARKS = [INDEX, INDEX_FUND].freeze

    def index_change = result.benchmarks[INDEX]
    def index_change_with_dividends = result.benchmarks[INDEX_FUND]
  end
end
