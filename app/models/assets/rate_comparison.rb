# frozen_string_literal: true

module Assets
  # Two interest rates on the first and the last day they share, and the gap between them on each.
  class RateComparison
    Day = Data.define(:date, :main, :comparison) do
      def gap = main - comparison
    end

    attr_reader :first, :last

    def initialize(main_values:, comparison_values:)
      main = main_values.index_by(&:date)
      comparison = comparison_values.index_by(&:date)
      @first, @last = (main.keys & comparison.keys).minmax.map do |date|
        Day.new(date, main[date].close, comparison[date].close)
      end
    end

    def main_change = last.main - first.main

    def comparison_change = last.comparison - first.comparison
  end
end
