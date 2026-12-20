# frozen_string_literal: true

module Indicators
  class ScreenerScanService
    include Callable

    def initialize(criteria:, asset_scope:)
      @criteria    = criteria
      @asset_scope = asset_scope
    end

    def call
      answers = ConditionEvaluationService.answers(@asset_scope.map { |asset| [@criteria, asset] })
      answers.filter_map do |(_, asset), answer|
        { asset: asset, value: answer.value, bar_date: answer.bar_date } if answer.holds?
      end
    end
  end
end
