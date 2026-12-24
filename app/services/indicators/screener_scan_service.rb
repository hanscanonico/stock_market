# frozen_string_literal: true

module Indicators
  class ScreenerScanService
    include Callable

    class UnreadableCriteriaError < StandardError; end

    # Those that can come to match in a day: for most conditions, nine in ten start from the 100 nearest (ADR 0026).
    NEAR = 100

    # +matches+ are hashes of an asset, its value and the date of its bar. +near+ are the symbols of those that could
    # come to match during a session, the nearest first.
    Result = Data.define(:matches, :near) do
      def initialize(near: [], **) = super
    end

    def initialize(criteria:, asset_scope:)
      @criteria    = criteria
      @asset_scope = asset_scope
    end

    def call
      readable!
      matches = answers.filter_map do |(_, asset), (answer, _distance)|
        { asset: asset, value: answer.value, bar_date: answer.bar_date } if answer.holds?
      end
      Result.new(matches: matches, near: near)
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

    def near
      ranked = answers.filter_map do |(_, asset), (_answer, distance)|
        [distance, asset.symbol] if distance && @criteria.readable_in_session_of?(asset)
      end
      ranked.min(NEAR).map(&:last)
    end
  end
end
