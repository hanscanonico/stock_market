# frozen_string_literal: true

module Assistant
  # One indicator against a number, the price or another indicator, as every tool that takes a condition reads it.
  module Condition
    PERIOD = { type: "integer", description: "In days, for indicators that take one" }.freeze
    OUTPUT = { type: "string", description: "Which value, for indicators with several, such as signal for macd" }.freeze
    CONDITION = {
      indicator: { type: "string", enum: Lookup::INDICATORS }, period: PERIOD, output: OUTPUT,
      comparator: { type: "string", enum: IndicatorAlert::COMPARATORS },
      threshold: { type: "number", description: "The value to compare with, unless compare_indicator is given" },
      compare_indicator: { type: "string", enum: ["price", *Lookup::INDICATORS] },
      compare_period: PERIOD, compare_output: OUTPUT
    }.freeze
    CATEGORY = { type: "string", enum: Screeners::AssetScope::CHOICES, description: "Every asset unless given" }.freeze
    NEEDED = %w[indicator comparator].freeze

    private

    # Under the names of our records.
    def condition_of(indicator:, comparator:, threshold: nil, compare_indicator: nil, **sides)
      compared = operand(compare_indicator, sides[:compare_period], sides[:compare_output])
      operand(indicator, sides[:period], sides[:output]).merge(
        comparator: comparator, threshold: threshold, compare_kind: compared[:indicator_kind],
        compare_period: compared[:period], compare_output: compared[:output]
      )
    end

    # The other way round, for a rule of an Arena strategy.
    def terms_of(rule)
      shown = rule.displayed
      { indicator: shown.indicator_kind, period: shown.period, output: shown.output, comparator: shown.comparator,
        threshold: shown.finite_threshold, compare_indicator: shown.compare_kind, compare_period: shown.compare_period,
        compare_output: shown.compare_output, watch: shown.watch }.compact
    end

    # With the usual period, and the output of an indicator that has only one.
    def operand(kind, period, output)
      config = IndicatorConfig::REGISTRY[kind&.to_sym] or return { indicator_kind: kind }
      outputs = config.alert_outputs.keys
      output ||= outputs.first if outputs.one?
      unless outputs.include?(output)
        raise Refusal, I18n.t("assistant.metrics", indicator: config.abbr, outputs: outputs.join(", "))
      end

      { indicator_kind: kind, period: (period || config.default_period if config.takes_period?), output: output }
    end
  end
end
