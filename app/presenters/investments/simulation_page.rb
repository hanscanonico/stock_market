# frozen_string_literal: true

module Investments
  # Rate limiting and guest tracking are side effects and stay in the controller.
  class SimulationPage
    include SimulationFigures

    DEFAULT_FREQUENCY = "monthly"

    def self.build(params:)
      new(params: params)
    end

    def initialize(params:)
      @params = params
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

    def performing_simulation?
      asset_symbol.present? && amount.present? && start_date.present?
    end

    def categories = Asset::CATEGORIES - %w[interest_rate]

    def assets
      @assets ||= Asset.buyable.in_name_order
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

      @result = asset && !unbuyable_asset ? run_simulation : nil
    end

    # Those of a simulation that runs up to today. An earlier end keeps its close.
    def live_prices
      assets = runs_to_today? ? [asset, comparison_asset].compact.uniq : []
      @live_prices ||= LiveQuotes::PriceList.new(assets, extended_hours: false)
    end

    def holdings
      LiveSimulation.sign([[asset, result], ([comparison_asset, result[:comparison]] if compared?)].compact)
    end

    def chart_data
      result&.dig(:chart_data)
    end

    def chart_options
      return nil unless chart_data

      @chart_options ||= Charts::OptionsBuilderService.call(
        number_format: two_currencies? ? Charts::NumberFormat::PLAIN : Charts::NumberFormat.money(asset.currency_or_usd),
        begin_at_zero: true,
        enable_zoom: false
      )
    end

    def chart_label
      label = I18n.t("investment_simulations.chart.title")
      compared? ? "#{label} - #{asset.processed_name} vs #{comparison_asset.processed_name}" : label
    end

    # The axis has no unit for two currencies.
    def chart_units
      return unless two_currencies?

      units = [asset, comparison_asset].map do |shown|
        I18n.t("investment_simulations.chart.unit",
               name: shown.processed_name, unit: ApplicationController.helpers.currency_unit(shown.currency_or_usd))
      end
      units.join(", ")
    end

    def futures?
      [asset, (comparison_asset if compared?)].compact.any? { |shown| shown.category == "commodity" }
    end

    def unbuyable_asset
      [asset, comparison_asset].compact.find { |chosen| assets.exclude?(chosen) }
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
        asset: asset, amount: amount, start_date: start_date, end_date: end_date, frequency: frequency,
        current_price: current_price_of(asset)
      )

      if comparison_asset && main_result
        Investments::SimulationComparisonService.call(
          main_result: main_result, comparison_asset: comparison_asset,
          amount: amount, start_date: start_date, end_date: end_date, frequency: frequency,
          current_price: current_price_of(comparison_asset)
        )
      else
        main_result
      end
    end

    def runs_to_today? = end_date.nil? || end_date == Date.current

    def current_price_of(shown)
      live = live_prices.price_of(shown)
      live.price if live&.ahead_of_closes?
    end

    def simulation_error_reason
      return unbuyable_reason if unbuyable_asset
      return :no_amount unless amount.present? && amount.positive?
      return :no_start_date if start_date.blank?
      return :start_in_future if start_date.future?
      return :start_after_end if end_date && start_date > end_date

      :no_data
    end

    def unbuyable_reason = unbuyable_asset.category == "interest_rate" ? :rate : :not_buyable

    def parse_date(value)
      return nil if value.blank?

      Date.parse(value)
    rescue ArgumentError, TypeError
      nil
    end
  end
end
