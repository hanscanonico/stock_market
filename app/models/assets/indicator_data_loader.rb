# frozen_string_literal: true

module Assets
  class IndicatorDataLoader
    include Assets::PipelineSteps

    Result = Struct.new(
      :asset, :asset_values,
      :start_date, :end_date,
      :comparison_asset,
      :display_currency,
      :converted_asset_values,
      keyword_init: true
    )

    def self.call(params:, ability:)
      new(params: params, ability: ability).call
    end

    def initialize(params:, ability:)
      @params = params
      @ability = ability
    end

    def call
      load_asset_data
      gate_history
      gate_comparison
      load_comparison_marker
      load_display_currency
      gate_currency
      convert_main_values
      build_result
    end

    private

    def load_comparison_marker
      return if @compare_with_blocked || @params[:compare_with].blank?

      @comparison_asset = Asset.find_by_symbol(CGI.unescape(@params[:compare_with].to_s))
    end

    def load_display_currency
      comparison_values = @comparison_asset&.asset_values&.by_date_range(@start_date, @end_date)
      result = Currencies::DisplayCurrencyResolverService.call(
        requested: @params[:display_currency].to_s.upcase,
        asset: @asset,
        asset_values: @asset_values,
        comparison_asset: @comparison_asset,
        comparison_values: comparison_values,
        comparison_mode: @params[:comparison_mode] == "1"
      )
      @display_currency = result.display_currency
    end

    def convert_main_values
      @converted_asset_values = Currencies::ConverterService.call(
        asset_values: @asset_values, source_currency: @asset.currency,
        target_currency: @display_currency || @asset.currency, start_date: @start_date, end_date: @end_date
      )
    end

    def build_result
      Result.new(
        asset: @asset,
        asset_values: @asset_values,
        start_date: @start_date,
        end_date: @end_date,
        comparison_asset: @comparison_asset,
        display_currency: @display_currency,
        converted_asset_values: @converted_asset_values
      )
    end
  end
end
