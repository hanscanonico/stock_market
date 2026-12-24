# frozen_string_literal: true

module LargestEtfs
  class IndexPage < GroupReturns::BenchmarkedPage
    def label(row) = "#{row.name} (#{row.symbol})"
    def months = @months ||= PeriodPage.months
    def quarters = @quarters ||= PeriodPage.quarters
    def years = @years ||= PeriodPage.years

    private

    def members = LargestUsEtfs
  end
end
