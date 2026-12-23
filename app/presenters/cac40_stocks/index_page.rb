# frozen_string_literal: true

module Cac40Stocks
  class IndexPage < GroupReturns::IndexPage
    def risen = changes.count(&:positive?)
    def months = @months ||= PeriodPage.months
    def quarters = @quarters ||= PeriodPage.quarters
    def years = @years ||= PeriodPage.years

    private

    def members = Cac40
  end
end
