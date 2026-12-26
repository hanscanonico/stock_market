# frozen_string_literal: true

module Assistant
  class GetIndicators < Tool
    USUAL = [{ kind: "rsi" }, { kind: "sma", period: 50 }, { kind: "sma", period: 200 }, { kind: "macd" }].freeze
    MOST = 10

    Asked = Data.define(:config, :period) do
      def specs
        config.alert_outputs.keys.index_with do |output|
          Indicators::IndicatorSpec.new(kind: config.kind, period: period, params: config.params, output: output)
        end
      end
    end

    tool_name "get_indicators"
    title "Technical indicators of an asset"
    description "Technical indicators of one asset, worked out on its daily closes, with the day of the last one. " \
                "Without a list: RSI 14, SMA 50, SMA 200 and MACD."
    input_schema(
      properties: {
        symbol: SYMBOL,
        indicators: {
          type: "array", minItems: 1, maxItems: MOST,
          items: { type: "object", required: ["kind"], additionalProperties: false,
                   properties: { kind: { type: "string", enum: IndicatorConfig::REGISTRY.keys.map(&:to_s) },
                                 period: { type: "integer", description: "In days, for those that take one" } } }
        }
      },
      required: ["symbol"]
    )
    annotations(**READS)

    def answer(symbol:, indicators: USUAL)
      asset = asset_named(symbol)
      asked = indicators.map { |indicator| asked_for(**indicator.symbolize_keys) }
      pairs = asked.flat_map { |indicator| indicator.specs.values }.uniq.map { |spec| [spec, asset] }
      readings = Indicators::ConditionEvaluationService.readings(pairs).transform_keys(&:first)

      { symbol: asset.symbol, name: asset.processed_name, **AssetFacts.unit(asset),
        indicators: asked.map { |indicator| row(indicator, readings) } }
    end

    private

    def asked_for(kind:, period: nil)
      config = IndicatorConfig::REGISTRY.fetch(kind.to_sym)
      return Asked.new(config: config, period: nil) unless config.takes_period?

      periods = config.workable_periods
      period ||= config.default_period
      return Asked.new(config: config, period: period) if periods.cover?(period)

      raise Refusal, I18n.t("assistant.period_out_of_range", indicator: config.abbr, min: periods.min, max: periods.max)
    end

    def row(indicator, readings)
      read = indicator.specs.transform_values { |spec| readings[spec] }
      values = read.transform_values { |reading| AssetFacts.figure(reading&.value) }
      { indicator: indicator.config.kind, name: indicator.config.abbr, period: indicator.period, values: values,
        as_of: read.values.compact.first&.bar_date,
        note: (I18n.t("assistant.too_young") if values.values.none?) }.compact
    end
  end
end
