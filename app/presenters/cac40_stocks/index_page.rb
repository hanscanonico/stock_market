# frozen_string_literal: true

module Cac40Stocks
  class IndexPage < GroupReturns::IndexPage
    include GroupReturns::CurrentPrices

    GROUP = "cac-40-stocks"

    def risen = changes.count(&:positive?)
    def months = @months ||= PeriodPage.months
    def quarters = @quarters ||= PeriodPage.quarters
    def years = @years ||= PeriodPage.years
    def summary = "cac40_stocks/summary"

    private

    def members = Cac40
  end
end
