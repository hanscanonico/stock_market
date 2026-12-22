# frozen_string_literal: true

module IndicatorAlerts
  # Where the series of each alert stand on its asset's evaluated bar (GLOSSARY.md).
  class CurrentValues
    Side = Data.define(:kind, :period, :output, :value)
    Line = Data.define(:bar_date, :sides)

    def self.build(alerts:) = new(alerts)

    def initialize(alerts)
      pairs = alerts.flat_map { |alert| alert.indicator_specs.map { |spec| [spec, alert.asset] } }
      @readings = Indicators::ConditionEvaluationService.readings(pairs)
    end

    # The price comes first, as it does in the condition.
    def for(alert)
      specs = alert.indicator_specs.sort_by.with_index { |spec, i| [spec.kind == "price" ? 0 : 1, i] }
      readings = specs.map { |spec| @readings.fetch([spec, alert.asset]) }
      sides = specs.zip(readings).map do |spec, reading|
        Side.new(kind: spec.kind, period: spec.period, output: spec.output, value: reading.value)
      end
      Line.new(bar_date: readings.first.bar_date, sides: sides)
    end
  end
end
