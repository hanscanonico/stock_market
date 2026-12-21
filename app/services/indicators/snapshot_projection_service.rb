# frozen_string_literal: true

module Indicators
  # Reads through the same module the alert job tests conditions with, so a snapshot equals what it saw.
  # Only alerts drive the spec set; see docs/adr/0002-indicator-projection.md.
  class SnapshotProjectionService
    include Callable

    def initialize(asset:)
      @asset = asset
    end

    def call
      specs = distinct_specs
      return 0 if specs.empty?

      readings = ConditionEvaluationService.readings(specs.map { |spec| [spec, @asset] })
      storable = readings.select { |_, reading| storable?(reading.value) }
      storable.each { |(spec, _), reading| record(spec, reading) }
      storable.size
    end

    private

    def distinct_specs
      IndicatorAlert.active.where(asset_id: @asset.id).flat_map(&:indicator_specs).uniq
    end

    def storable?(value)
      !value.nil? && IndicatorSnapshot.fits_numeric_column?(:value, value)
    end

    def record(spec, reading)
      IndicatorSnapshot.record!(asset_id: @asset.id, date: reading.bar_date, spec: spec, value: reading.value)
    end
  end
end
