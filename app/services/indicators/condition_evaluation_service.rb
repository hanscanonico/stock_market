# frozen_string_literal: true

module Indicators
  # Answers conditions and reads series on each asset's evaluated bar (GLOSSARY.md), loading bars in bulk.
  class ConditionEvaluationService
    ROWS_PER_QUERY = 20_000
    # A crossing reads the bar before the evaluated one, and a distance the usual move of the last few days.
    MIN_ROWS = IndicatorConfig::ROW_BUFFER

    # +as_of+ reads the bars a past day could see. +newest+ holds a day still in progress for some assets,
    # { asset id => bar }, read after the bars of the days before it.
    def self.answers(condition_asset_pairs, as_of: nil, newest: {})
      new(condition_asset_pairs, as_of: as_of, newest: newest) { |bars, condition| bars.answer(condition) }.call
    end

    # Each answer with the condition's distance, see Bars#distance.
    def self.answers_with_distances(condition_asset_pairs)
      new(condition_asset_pairs) { |bars, condition| [bars.answer(condition), bars.distance(condition)] }.call
    end

    def self.readings(spec_asset_pairs, as_of: nil, newest: {})
      new(spec_asset_pairs, as_of: as_of, newest: newest) { |bars, spec| bars.reading(spec) }.call
    end

    def self.window_for(spec)
      [spec.rows_needed, MIN_ROWS].max
    end

    def self.rows_needed(condition)
      condition.indicator_specs.map { |spec| window_for(spec) }.max
    end

    def initialize(pairs, as_of: nil, newest: {}, &ask)
      @pairs = pairs.to_a
      @as_of = as_of
      @newest = newest
      @ask = ask
    end

    def call
      results = {}
      pairs_by_asset = @pairs.group_by(&:last)
      pairs_by_asset.group_by { |_, asset_pairs| rows_for(asset_pairs) }.each do |count, groups|
        groups.each_slice([ROWS_PER_QUERY / count, 1].max) do |slice|
          rows_by_asset = Assets::Value.trailing_by_asset(slice.map { |asset, _| asset.id }, count, as_of: @as_of)
          slice.each { |asset, asset_pairs| answer_all(asset, asset_pairs, rows_by_asset.fetch(asset.id, []), results) }
        end
      end
      results
    end

    private

    def answer_all(asset, asset_pairs, rows, results)
      bars = Bars.new(asset, with_newest(rows, @newest[asset.id]))
      asset_pairs.each { |pair| results[pair] = @ask.call(bars, pair.first) }
    end

    def with_newest(rows, bar)
      bar ? rows.take_while { |row| row.date < bar.days.first.date }.concat(bar.days) : rows
    end

    def rows_for(asset_pairs)
      asset_pairs.filter_map { |subject, _| rows_needed(subject) }.max || MIN_ROWS
    end

    # A subject that raises here raises again, and is reported, when its bars are read.
    def rows_needed(subject)
      self.class.rows_needed(subject)
    rescue StandardError
      nil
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
      rescue StandardError => e
        report(e, condition.comparator)
        Answer.new(state: :cant_tell, bar_date: @bar_date, value: nil)
      end

      # How many of its usual daily moves the gap between both sides is wide: a unit that suits any indicator. Nil on
      # the side the condition asks for.
      def distance(condition)
        gaps = recent_gaps(condition)
        level = Comparator.fetch(Comparator.level(condition.comparator))
        return if gaps.size < 2 || level.met?(curr_left: gaps.last, curr_right: 0)

        moves = gaps.each_cons(2).map { |before, after| (after - before).abs }
        gaps.last.abs * moves.size / moves.sum if moves.sum.positive?
      rescue StandardError => e
        report(e, condition.comparator)
        nil
      end

      private

      # Ends at the evaluated bar, or is empty.
      def recent_gaps(condition)
        left, right = [IndicatorSpec.left(condition), IndicatorSpec.compare(condition)].compact.map { recent(it) }
        right ||= Array.new(MIN_ROWS, condition.threshold)
        return [] if [left, right].any? { |side| side.last.nil? }

        left.reverse.zip(right.reverse).take_while(&:all?).map { |values| values.map(&:to_f).reduce(:-) }.reverse
      end

      def recent(spec) = Array(series(spec)).last(MIN_ROWS)

      def right_side(condition)
        return [condition.threshold.to_f] * 2 if condition.threshold.present?

        prev_and_current(IndicatorSpec.compare(condition))
      end

      def state(condition, left, right)
        condition.state_for(left, right)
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

        rows = @rows.last(ConditionEvaluationService.window_for(spec))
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
