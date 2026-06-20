# frozen_string_literal: true

module Indicators
  class ScreenerScanService
    include Callable

    BUFFER = 5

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
      @rows_needed ||= begin
        config = IndicatorConfig::REGISTRY[@criteria.indicator_kind.to_sym]
        period = @criteria.period.to_i
        compare_period = @criteria.compare_period.to_i
        base = [period, compare_period].max
        base + config.warmup_extra(@criteria.params || {}) + BUFFER
      end
    end

    def load_values(asset_id)
      Assets::Value
        .where(asset_id: asset_id)
        .order(date: :asc)
        .last(rows_needed)
    end
  end
end
