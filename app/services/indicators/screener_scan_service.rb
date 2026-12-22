# frozen_string_literal: true

module Indicators
  class ScreenerScanService
    include Callable

    class UnreadableCriteriaError < StandardError; end

    def initialize(criteria:, asset_scope:)
      @criteria    = criteria
      @asset_scope = asset_scope
    end

    def call
      readable!
      answers = ConditionEvaluationService.answers(@asset_scope.map { |asset| [@criteria, asset] })
      answers.filter_map do |(_, asset), answer|
        { asset: asset, value: answer.value, bar_date: answer.bar_date } if answer.holds?
      end
    end

    private

    # Every asset shares the one criterion, so one that can't be read fails the scan, not finds nothing.
    def readable!
      ConditionEvaluationService.rows_needed(@criteria)
    rescue StandardError => e
      raise UnreadableCriteriaError, e.message
    end
  end
end
