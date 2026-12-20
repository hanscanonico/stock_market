# frozen_string_literal: true

module Indicators
  # Answers conditions and reads series on each asset's evaluated bar (GLOSSARY.md), loading bars in bulk.
  # Each series sees only its own warmup-sized window, so every caller gets the same value.
  class ConditionEvaluationService
    ROWS_PER_QUERY = 20_000
    # A crossing reads the bar before the evaluated one.
    MIN_ROWS = 2

    # pairs: [[condition, asset], ...] -> { [condition, asset] => Answer }
    def self.answers(pairs)
      new(pairs) { |bars, condition| bars.answer(condition) }.call
    end

    # pairs: [[IndicatorSpec, asset], ...] -> { [spec, asset] => Reading }
    def self.readings(pairs)
      new(pairs) { |bars, spec| bars.reading(spec) }.call
    end

    def self.rows_needed(spec)
      [spec.rows_needed, MIN_ROWS].max
    end

    def initialize(pairs, &ask)
      @pairs = pairs.to_a
      @ask = ask
    end

    def call
      results = {}
      @pairs.group_by(&:last).group_by { |_, asset_pairs| rows_needed(asset_pairs) }.each do |count, groups|
        groups.each_slice([ROWS_PER_QUERY / count, 1].max) do |slice|
          rows_by_asset = Assets::Value.trailing_by_asset(slice.map { |asset, _| asset.id }, count)
          slice.each { |asset, asset_pairs| answer_all(asset, asset_pairs, rows_by_asset.fetch(asset.id, []), results) }
        end
      end
      results
    end

    private

    def answer_all(asset, asset_pairs, rows, results)
      bars = Bars.new(asset, rows)
      asset_pairs.each { |pair| results[pair] = @ask.call(bars, pair.first) }
    end

    def rows_needed(asset_pairs)
      asset_pairs.flat_map { |subject, _| subject.indicator_specs }.map { |spec| self.class.rows_needed(spec) }.max
    end

    class Bars
      def initialize(asset, rows)
        @asset = asset
        @rows = rows
        @bar_date = rows.last&.date
        @series = {}
      end

      def reading(spec)
        Reading.new(bar_date: @bar_date, value: prev_and_current(spec)&.last)
      end

      def answer(condition)
        left = prev_and_current(IndicatorSpec.left(condition))
        Answer.new(state: state(condition, left, right_side(condition)), bar_date: @bar_date, value: left&.last)
      end

      private

      def right_side(condition)
        return [condition.threshold.to_f] * 2 if condition.threshold.present?

        prev_and_current(IndicatorSpec.compare(condition))
      end

      def state(condition, left, right)
        needed = condition.crosses? ? 2 : 1
        return :cant_tell if [left, right].any? { |pair| pair.nil? || pair.last(needed).any?(&:nil?) }

        met = condition.condition_met?(curr_left: left[1], curr_right: right[1], prev_left: left[0],
                                       prev_right: right[0])
        met ? :holds : :does_not_hold
      rescue StandardError => e
        report(e, condition.comparator)
        :cant_tell
      end

      def prev_and_current(spec)
        series = series(spec)
        series && [series[-2], series[-1]]
      end

      def series(spec)
        @series.fetch(spec) { @series[spec] = compute(spec) }
      end

      def compute(spec)
        return [] if @rows.empty?

        rows = @rows.last(ConditionEvaluationService.rows_needed(spec))
        SeriesResolverService.call(asset_values: rows, kind: spec.kind, period: spec.period,
                                   params: spec.params, output: spec.output)
      rescue StandardError => e
        report(e, spec.spec_key)
        nil
      end

      def report(error, subject)
        Rails.logger.error("ConditionEvaluationService #{@asset.symbol} #{subject}: #{error.message}")
        Sentry.capture_exception(error, extra: { symbol: @asset.symbol, subject: subject }) if Sentry.initialized?
      end
    end
    private_constant :Bars
  end
end
