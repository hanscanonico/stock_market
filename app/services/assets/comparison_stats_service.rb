# frozen_string_literal: true

module Assets
  class ComparisonStatsService
    include Callable

    def initialize(main_asset_values:, comparison_asset_values:)
      @main_asset_values = main_asset_values
      @comparison_asset_values = comparison_asset_values
    end

    def call
      return unless @main_asset_values.many? && @comparison_asset_values.many?

      main_by_date = @main_asset_values.index_by(&:date)
      comparison_by_date = @comparison_asset_values.index_by(&:date)
      from, to = (main_by_date.keys & comparison_by_date.keys).minmax
      return unless from

      main = percent_change(main_by_date, from, to)
      comparison = percent_change(comparison_by_date, from, to)
      { period: { from: from, to: to }, main: main, comparison: comparison, difference: main - comparison }
    end

    private

    def percent_change(values_by_date, from, to)
      PriceChange.new(first_price: values_by_date[from].close, last_price: values_by_date[to].close).percent_change
    end
  end
end
