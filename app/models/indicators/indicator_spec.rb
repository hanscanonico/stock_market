# frozen_string_literal: true

module Indicators
  # Identity of a single computable indicator series: its kind, period, params,
  # and which output column to read. Two alerts (or an alert's left and compare
  # sides) that reference the same tuple share one spec, so the projection
  # computes their value once. spec_key is the stable identity used as the
  # snapshot's uniqueness key.
  class IndicatorSpec
    attr_reader :kind, :period, :params, :output

    # The left-hand (subject) series of an alert or screener criterion.
    def self.left(condition)
      new(kind: condition.indicator_kind, period: condition.period,
          params: condition.params, output: condition.output)
    end

    # The right-hand (compare) series, present only when the condition compares
    # against another indicator rather than a constant threshold.
    def self.compare(condition)
      return nil if condition.compare_kind.blank?

      new(kind: condition.compare_kind, period: condition.compare_period, params: {},
          output: condition.compare_output)
    end

    def initialize(kind:, period:, params:, output:)
      @kind = kind.to_s
      @period = period
      @params = (params || {}).to_h
      @output = output.to_s
    end

    # Canonical, order-independent fingerprint of the params hash ("" when empty).
    def params_digest
      return "" if @params.blank?

      @params.sort_by { |key, _| key.to_s }.to_h.to_json
    end

    def spec_key
      [@kind, @period, params_digest, @output].join("|")
    end

    def eql?(other)
      other.is_a?(IndicatorSpec) && spec_key == other.spec_key
    end
    alias == eql?

    delegate :hash, to: :spec_key
  end
end
