# frozen_string_literal: true

module Indicators
  # Alerts referencing the same series share one spec, so the projection computes it once; spec_key
  # is the snapshot uniqueness key.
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

    def rows_needed
      IndicatorConfig::REGISTRY[@kind.to_sym]&.rows_needed(period: @period, params: @params) || 0
    end

    def reads_days_in_progress? = @kind == "price" || config&.reads_days_in_progress? || false
    def needs_range? = config&.needs_range? || false
    def paned? = config&.paned? || false
    def readable_from?(bar) = @kind == "price" || config&.readable_from?(bar) || false

    def indicator_specs
      [self]
    end

    def spec_key
      [@kind, @period, params_digest, @output].join("|")
    end

    def eql?(other)
      other.is_a?(IndicatorSpec) && spec_key == other.spec_key
    end
    alias == eql?

    delegate :hash, to: :spec_key

    private

    def config = IndicatorConfig::REGISTRY[@kind.to_sym]
  end
end
