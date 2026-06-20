# frozen_string_literal: true

module Investments
  # Read-side view model for InvestmentSimulationsController#index. Assembles the
  # selected asset(s), runs the simulation, and builds the chart — performing no
  # writes. Rate limiting and guest-tracking side effects stay in the controller.
  class SimulationPage
    DEFAULT_FREQUENCY = "monthly"

    def self.build(params:, ability:)
      new(params: params, ability: ability)
    end

    def initialize(params:, ability:)
      @params = params
      @ability = ability
    end

    # --- Parsed inputs ---

    def amount
      @amount ||= @params[:amount].presence&.to_f
    end

    def start_date
      return @start_date if defined?(@start_date)

      @start_date = parse_date(@params[:start_date])
    end

    def end_date
      return @end_date if defined?(@end_date)

      @end_date = parse_date(@params[:end_date])
    end

    def frequency
      @frequency ||= @params[:frequency].presence || DEFAULT_FREQUENCY
    end

    def asset_symbol
      @params[:asset_symbol]
    end

    # nil once the comparison is gated away for non-pro users.
    def comparison_asset_symbol
      return nil if comparison_locked?

      @params[:comparison_asset_symbol].presence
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

    # --- Loaded records ---

    def assets
      @assets ||= Asset.order(:name)
    end

    def asset
      return @asset if defined?(@asset)

      @asset = asset_symbol.present? ? Asset.find_by_symbol(asset_symbol) : nil
    end

    def comparison_asset
      return @comparison_asset if defined?(@comparison_asset)

      @comparison_asset = comparison_asset_symbol.present? ? Asset.find_by_symbol(comparison_asset_symbol) : nil
    end

    # --- Simulation + chart ---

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

    def simulation_error
      return nil unless asset && result.nil?

      simulation_error_reason
    end

    private

    def comparison_locked?
      return @comparison_locked if defined?(@comparison_locked)

      @comparison_locked = @params[:comparison_asset_symbol].present? &&
                           @ability.cannot?(:compare_simulation, :investment)
    end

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
      title += " - #{asset.name} vs #{comparison_asset.name}" if comparison_asset
      title
    end

    def simulation_error_reason
      return :no_amount unless amount.present? && amount.positive?
      return :no_start_date if start_date.blank?
      return :start_after_end if start_date > (end_date || Date.current)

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
