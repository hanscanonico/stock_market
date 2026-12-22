# frozen_string_literal: true

module Investments
  # Rate limiting and guest tracking are side effects and stay in the controller.
  class SimulationPage
    DEFAULT_FREQUENCY = "monthly"

    def self.build(params:, ability:)
      new(params: params, ability: ability)
    end

    def initialize(params:, ability:)
      @params = params
      @ability = ability
    end

    def amount
      @amount ||= @params[:amount].presence&.to_f
    end

    def start_date
      return @start_date if defined?(@start_date)

      @start_date = parse_date(@params[:start_date])
    end

    def end_date
      return @end_date if defined?(@end_date)

      @end_date = parse_date(@params[:end_date])&.then { |date| [date, Date.current].min }
    end

    def frequency
      @frequency ||= @params[:frequency].presence || DEFAULT_FREQUENCY
    end

    def asset_symbol
      SymbolsNames::Successors.current(@params[:asset_symbol])
    end

    def comparison_asset_symbol
      SymbolsNames::Successors.current(@params[:comparison_asset_symbol].presence)
    end

    def quick_select_base_params
      {
        asset_symbol: asset_symbol,
        comparison_asset_symbol: comparison_asset_symbol,
        amount: amount,
        frequency: frequency
      }.compact
    end

    def performing_simulation?
      asset_symbol.present? && amount.present? && start_date.present?
    end

    def assets
      @assets ||= Asset.in_name_order
    end

    def asset
      return @asset if defined?(@asset)

      @asset = asset_symbol.present? ? Asset.find_by_symbol(asset_symbol) : nil
    end

    def comparison_asset
      return @comparison_asset if defined?(@comparison_asset)

      @comparison_asset = comparison_asset_symbol.present? ? Asset.find_by_symbol(comparison_asset_symbol) : nil
    end

    def result
      return @result if defined?(@result)

      @result = asset ? run_simulation : nil
    end

    def chart_data
      result&.dig(:chart_data)
    end

    def chart_options
      return nil unless chart_data

      @chart_options ||= Charts::OptionsBuilderService.call(
        type: :investment_simulation,
        title: chart_title,
        y_axis_label: "Amount ($)",
        begin_at_zero: true,
        enable_zoom: false
      )
    end

    def comparison_starts_apart?
      result[:comparison][:start_date] != result[:start_date]
    end

    def simulation_error
      return nil unless asset && result.nil?

      simulation_error_reason
    end

    private

    def run_simulation
      main_result = Investments::SimulationCalculatorService.call(
        asset: asset, amount: amount, start_date: start_date, end_date: end_date, frequency: frequency
      )

      if comparison_asset && main_result
        Investments::SimulationComparisonService.call(
          main_result: main_result, comparison_asset: comparison_asset,
          amount: amount, start_date: start_date, end_date: end_date, frequency: frequency
        )
      else
        main_result
      end
    end

    def chart_title
      title = "Investment Growth Over Time"
      title += " - #{asset.processed_name} vs #{comparison_asset.processed_name}" if comparison_asset
      title
    end

    def simulation_error_reason
      return :no_amount unless amount.present? && amount.positive?
      return :no_start_date if start_date.blank?
      return :start_in_future if start_date.future?
      return :start_after_end if end_date && start_date > end_date

      :no_data
    end

    def parse_date(value)
      return nil if value.blank?

      Date.parse(value)
    rescue ArgumentError, TypeError
      nil
    end
  end
end
