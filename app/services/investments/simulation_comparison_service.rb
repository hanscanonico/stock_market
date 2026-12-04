# frozen_string_literal: true

module Investments
  class SimulationComparisonService
    include Callable
    include ChartDatasetHelper

    def initialize(main_result:, comparison_asset:, amount:, start_date:, end_date:, frequency:)
      @main_result = main_result
      @comparison_asset = comparison_asset
      @amount = amount
      @start_date = start_date
      @end_date = end_date
      @frequency = frequency
    end

    def call
      comparison_result = calculate_comparison
      return @main_result unless comparison_result

      merge_results(comparison_result)
    end

    private

    def calculate_comparison
      comparison_calc = SimulationCalculatorService.new(
        asset: @comparison_asset,
        amount: @amount,
        start_date: @start_date,
        end_date: @end_date,
        frequency: @frequency
      )
      comparison_calc.call
    end

    def merge_results(comparison_result)
      result = @main_result.dup
      result[:comparison] = comparison_result
      result[:chart_data] = merge_chart_data(comparison_result[:chart_data]) if comparison_result[:chart_data]
      result
    end

    def merge_chart_data(comparison_chart_data)
      return @main_result[:chart_data] unless valid_comparison_data?(comparison_chart_data)

      main_data = @main_result[:chart_data]
      comparison_portfolio_values = extract_comparison_portfolio_values(comparison_chart_data)
      comparison_by_date = build_comparison_data_map(comparison_chart_data[:labels], comparison_portfolio_values)
      aligned_comparison_data = align_comparison_data(main_data[:labels], comparison_by_date)

      add_comparison_dataset(main_data, aligned_comparison_data, @comparison_asset.name)
    end

    def valid_comparison_data?(comparison_chart_data)
      comparison_chart_data && comparison_chart_data[:labels].any?
    end

    def extract_comparison_portfolio_values(comparison_chart_data)
      portfolio_dataset = comparison_chart_data[:datasets].find do |dataset|
        dataset[:label] == I18n.t("investment_simulations.chart.portfolio_value")
      end
      portfolio_dataset&.dig(:data) || []
    end

    def build_comparison_data_map(labels, portfolio_values)
      labels.each_with_index.with_object({}) do |(label, index), map|
        map[label] = portfolio_values[index] if portfolio_values[index]
      end
    end

    def align_comparison_data(main_labels, comparison_by_date)
      main_labels.map { |label| comparison_by_date[label] }
    end

    def add_comparison_dataset(main_data, aligned_comparison_data, comparison_asset_name)
      datasets = main_data[:datasets].dup
      comparison_colors = Charts::OptionsBuilderService.dataset_colors(:comparison)
      datasets << build_dataset(
        label: I18n.t("investment_simulations.chart.comparison_portfolio_value", name: comparison_asset_name),
        data: aligned_comparison_data,
        border_color: comparison_colors[:border]
      )

      {
        labels: main_data[:labels],
        datasets: datasets
      }
    end
  end
end
