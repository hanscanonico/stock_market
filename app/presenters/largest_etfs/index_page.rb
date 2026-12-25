# frozen_string_literal: true

module LargestEtfs
  class IndexPage < GroupReturns::BenchmarkedPage
    include GroupReturns::ComparedNow

    GROUP = "largest-etfs"

    # Too many funds to follow them all: the first ones are at the current price, and the sentence stays on the closes.
    def compared_at_close? = now.present?

    def summary = "largest_etfs/summary"
    def label(row) = "#{row.name} (#{row.symbol})"
    def months = @months ||= PeriodPage.months
    def quarters = @quarters ||= PeriodPage.quarters
    def years = @years ||= PeriodPage.years

    private

    def members = LargestUsEtfs
    def followed_rows = members_of(super)
  end
end
