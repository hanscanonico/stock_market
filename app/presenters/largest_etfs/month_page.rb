# frozen_string_literal: true

module LargestEtfs
  class MonthPage < GroupReturns::MonthPage
    MEMBERS = LargestUsEtfs
    BENCHMARKS = [IndexPage::BENCHMARK].freeze

    def label(performer) = "#{performer.name} (#{performer.symbol})"
    def benchmark = result.benchmarks[IndexPage::BENCHMARK]
    def ahead = performers.count { |performer| performer.change_percent > benchmark }
  end
end
