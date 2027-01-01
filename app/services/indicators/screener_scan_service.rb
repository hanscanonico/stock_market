# frozen_string_literal: true

module Indicators
  class ScreenerScanService
    include Callable

    class UnreadableCriteriaError < StandardError; end

    # Those that can come to match in a day: for most conditions, nine in ten start from the 100 nearest (ADR 0026).
    NEAR = 100
    CLOSEST = 5

    # +matches+ are hashes of an asset, its value and the date of its bar. +near+ are the symbols of those that could
    # come to match during a session, the nearest first. +closest+ are like the matches, when there are none.
    Result = Data.define(:matches, :near, :closest) do
      def initialize(near: [], closest: [], **) = super
    end

    def initialize(criteria:, asset_scope:)
      @criteria    = criteria
      @asset_scope = asset_scope
    end

    def call
      readable!
      matches = answers.filter_map { |(_, asset), (answer, _distance)| found(asset, answer) if answer.holds? }
      Result.new(matches: matches, near: near, closest: matches.empty? ? closest : [])
    end

    private

    # Every asset shares the one criterion, so one that can't be read fails the scan, not finds nothing.
    def readable!
      ConditionEvaluationService.rows_needed(@criteria)
    rescue StandardError => e
      raise UnreadableCriteriaError, e.message
    end

    def answers
      @answers ||= ConditionEvaluationService.answers_with_distances(@asset_scope.map { |asset| [@criteria, asset] })
    end

    def found(asset, answer) = { asset: asset, value: answer.value, bar_date: answer.bar_date }

    def near
      ranked = answers.filter_map do |(_, asset), (_answer, distance)|
        [distance, asset.symbol] if distance && @criteria.readable_in_session_of?(asset)
      end
      ranked.min(NEAR).map(&:last)
    end

    # By the gap a reader sees, not in usual daily moves. An indicator in yen or in shares traded would rank the
    # assets by their size, and beside another indicator the value alone would not show the gap.
    def closest
      return [] unless @criteria.threshold && IndicatorConfig::REGISTRY[@criteria.indicator_kind.to_sym]&.unitless?

      misses = answers.filter_map { |(_, asset), (answer, _)| found(asset, answer) if short_of_it?(answer.value) }
      misses.min_by(CLOSEST) { |miss| [(miss[:value] - @criteria.threshold).abs, miss[:asset].symbol] }
    end

    # Past the threshold already, an asset has to come back before it can cross it.
    def short_of_it?(value)
      level = Comparator.fetch(Comparator.level(@criteria.comparator))
      value && !level.met?(curr_left: value, curr_right: @criteria.threshold)
    end
  end
end
