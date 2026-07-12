# frozen_string_literal: true

module Indicators
  # Rebuilds the derived indicator snapshots for one asset. For every distinct
  # indicator spec referenced by that asset's active alerts (both the subject and
  # any compare series), it computes the latest value and upserts a snapshot.
  #
  # Correct by construction: the value comes from the same SeriesResolverService
  # the on-demand alert path uses, over the same trailing window the alert job
  # loads (WINDOW), so a snapshot equals what the evaluator would compute today.
  # Only alerts drive the spec set — screener criteria are ad-hoc and transient,
  # so there is nothing durable to project for them.
  class SnapshotProjectionService
    include Callable

    # Matches EvaluateIndicatorAlertsJob::ROWS_PER_ASSET so the projection sees
    # the same history depth as the consumer (cumulative indicators depend on it).
    WINDOW = 500

    def initialize(asset:, on: nil)
      @asset = asset
      @on = on
    end

    # Returns the number of snapshots written.
    def call
      date = @on || @asset.asset_values.maximum(:date)
      return 0 if date.nil?

      specs = distinct_specs
      return 0 if specs.empty?

      rows = Assets::Value.where(asset_id: @asset.id).trailing(WINDOW)
      return 0 if rows.size < 2

      specs.count { |spec| project(spec, rows, date) }
    end

    private

    def distinct_specs
      IndicatorAlert.active.where(asset_id: @asset.id)
                    .flat_map { |alert| [IndicatorSpec.left(alert), IndicatorSpec.compare(alert)] }
                    .compact.uniq
    end

    # Returns the upsert result (truthy) when a snapshot was written, or nil when
    # the spec produced no value — so the caller can count writes.
    def project(spec, rows, date)
      value = latest_value(spec, rows)
      return if value.nil?

      IndicatorSnapshot.record!(asset_id: @asset.id, date: date, spec: spec, value: value)
    end

    def latest_value(spec, rows)
      series = SeriesResolverService.call(
        asset_values: rows, kind: spec.kind, period: spec.period,
        params: spec.params, output: spec.output
      )
      Array(series).compact.last
    rescue StandardError => e
      Rails.logger.error("SnapshotProjectionService #{@asset.symbol} #{spec.spec_key}: #{e.message}")
      Sentry.capture_exception(e, extra: { symbol: @asset.symbol, spec: spec.spec_key }) if Sentry.initialized?
      nil
    end
  end
end
