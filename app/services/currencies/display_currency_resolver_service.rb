# frozen_string_literal: true

module Currencies
  class DisplayCurrencyResolverService
    include Callable

    Result = Data.define(:display_currency, :available_currencies)

    def initialize(requested:, asset:, asset_values:, comparison_asset: nil, comparison_values: nil,
                   comparison_mode: false)
      @requested = requested
      @asset = asset
      @asset_values = asset_values
      @comparison_asset = comparison_asset
      @comparison_values = comparison_values
      @comparison_mode = comparison_mode
    end

    def call
      sources = [{ currency: @asset.currency, asset_values: @asset_values }]
      sources << { currency: @comparison_asset.currency, asset_values: @comparison_values } if @comparison_asset

      available = Currencies::AvailableTargetsService.with_coverage(sources: sources)

      resolved = if @comparison_asset
                   available.include?(@requested) && @comparison_mode ? @requested : nil
                 else
                   available.include?(@requested) ? @requested : @asset.currency
                 end

      Result.new(display_currency: resolved, available_currencies: available)
    end
  end
end
