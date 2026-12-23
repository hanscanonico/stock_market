# frozen_string_literal: true

module Cac40Stocks
  class PeriodPage < GroupReturns::PeriodPage
    INDEX = "^FCHI"
    # The index leaves dividends out; this fund, which tracks it, takes them in like the stocks.
    INDEX_FUND = HoldingPeriods::IndexPage::CAC40_FUND

    def self.members = Cac40
    def self.benchmarks = [INDEX, INDEX_FUND]

    def index_change = result.benchmarks[INDEX]
    def index_fund_change = result.benchmarks[INDEX_FUND]
  end
end
