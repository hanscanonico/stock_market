# frozen_string_literal: true

module LargestEtfs
  class PeriodPage < GroupReturns::PeriodPage
    def self.members = LargestUsEtfs
    def self.benchmarks = [IndexPage::BENCHMARK]

    def benchmark = result.benchmarks[IndexPage::BENCHMARK]
    def ahead = performers.count { |performer| performer.change_percent > benchmark }
  end
end
