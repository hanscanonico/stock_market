# frozen_string_literal: true

module Indicators
  class ScreenerScanService
    include Callable

    def initialize(criteria:, asset_scope:)
      @criteria    = criteria
      @asset_scope = asset_scope
    end

    def call
      results = []
      @asset_scope.find_each do |asset|
        rows = load_values(asset.id)
        next if rows.size < 2

        result = AlertEvaluatorService.call(alert: @criteria, asset_values: rows, warmup_values: [])
        results << { asset: asset, value: result[:value] } if result[:triggered]
      rescue StandardError => e
        # One asset's evaluation error must not abort the scan; keep going but
        # report so we learn about broken indicator configs.
        Rails.logger.error("ScreenerScanService: error evaluating #{asset.symbol}: #{e.message}")
        if Sentry.initialized?
          Sentry.capture_exception(e,
                                   extra: { symbol: asset.symbol,
                                            indicator: @criteria.indicator_kind })
        end
      end
      results
    end

    private

    def rows_needed
      @rows_needed ||= [
        series_rows(@criteria.indicator_kind, @criteria.period, @criteria.params),
        series_rows(@criteria.compare_kind, @criteria.compare_period, {})
      ].max
    end

    def series_rows(kind, period, params)
      config = IndicatorConfig::REGISTRY[kind&.to_sym]
      return IndicatorConfig::ROW_BUFFER unless config

      config.rows_needed(period: period, params: params)
    end

    def load_values(asset_id)
      Assets::Value.where(asset_id: asset_id).trailing(rows_needed)
    end
  end
end
