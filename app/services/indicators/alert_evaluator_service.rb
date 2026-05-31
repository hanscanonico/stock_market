# frozen_string_literal: true

module Indicators
  class AlertEvaluatorService
    include Callable

    def initialize(alert:, asset_values:, warmup_values: [])
      @alert         = alert
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      left  = resolve_series(@alert.indicator_kind, @alert.period, @alert.params, @alert.output)
      right = right_series

      curr_l = last_value(left)
      curr_r = last_value(right)
      return { triggered: false, value: nil } if curr_l.nil? || curr_r.nil?

      if crosses_comparator?
        prev_l = prev_value(left)
        prev_r = prev_value(right)
        return { triggered: false, value: nil } if prev_l.nil? || prev_r.nil?
      end

      triggered = condition_met?(@alert.comparator, prev_l, curr_l, prev_r, curr_r)
      { triggered: triggered, value: curr_l }
    end

    private

    def right_series
      if @alert.threshold.present?
        # constant series aligned to asset_values length
        Array.new(@asset_values.size, @alert.threshold.to_f)
      else
        resolve_series(
          @alert.compare_kind,
          @alert.compare_period,
          {},
          @alert.compare_output
        )
      end
    end

    def resolve_series(kind, period, params, output)
      SeriesResolverService.call(
        asset_values: @asset_values,
        warmup_values: @warmup_values,
        kind: kind,
        period: period,
        params: params,
        output: output
      )
    end

    def last_value(series)
      series.compact.last
    end

    def prev_value(series)
      non_nil = series.compact
      non_nil[-2]
    end

    def crosses_comparator?
      @alert.comparator.start_with?("crosses_")
    end

    def condition_met?(comparator, prev_l, curr_l, prev_r, curr_r)
      case comparator
      when "crosses_above"
        (prev_l - prev_r) <= 0 && (curr_l - curr_r).positive?
      when "crosses_below"
        (prev_l - prev_r) >= 0 && (curr_l - curr_r).negative?
      when "is_above"
        curr_l > curr_r
      when "is_below"
        curr_l < curr_r
      else
        false
      end
    end
  end
end
