# frozen_string_literal: true

module IndicatorAlerts
  # Where the series of each alert stand on its asset's evaluated bar (GLOSSARY.md).
  class CurrentValues
    Side = Data.define(:spec, :value)
    # +decimals+ tell the sides apart, and from the threshold: an RSI of 29.9991 from the 30 it fell below.
    Line = Data.define(:asset, :bar_date, :sides, :decimals)
    PRICE = Indicators::IndicatorSpec.new(kind: "price", period: nil, params: {}, output: "value")

    # +with_price+ adds the close to the conditions that leave it out. +newest+ is that of ConditionEvaluationService.
    def self.build(alerts:, as_of: nil, with_price: false, newest: {})
      new(alerts, as_of: as_of, with_price: with_price, newest: newest)
    end

    def initialize(alerts, as_of:, with_price:, newest:)
      @with_price = with_price
      pairs = alerts.flat_map { |alert| specs_for(alert).map { |spec| [spec, alert.asset] } }
      @readings = Indicators::ConditionEvaluationService.readings(pairs, as_of: as_of, newest: newest)
    end

    # The price comes first, as it does in the condition.
    def for(alert)
      specs = specs_for(alert)
      readings = specs.map { |spec| @readings.fetch([spec, alert.asset]) }
      sides = specs.zip(readings).map { |spec, reading| Side.new(spec: spec, value: reading.value) }
      Line.new(asset: alert.asset, bar_date: readings.first.bar_date, sides: sides,
               decimals: SmallNumber.decimals_apart([*readings.map(&:value), alert.threshold].compact))
    end

    private

    def specs_for(alert)
      prices, others = alert.indicator_specs.partition { |spec| spec.kind == PRICE.kind }
      prices = [PRICE] if prices.empty? && @with_price
      prices + others
    end
  end
end
