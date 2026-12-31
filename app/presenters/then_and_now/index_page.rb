# frozen_string_literal: true

module ThenAndNow
  # The ready pairs and the form, with the visitor's own pair under it once asked.
  class IndexPage
    attr_reader :question

    def self.build(symbol: nil, start: nil, other: nil)
      new(question: Question.new(symbol: symbol, start: start, other: other))
    end

    def initialize(question:)
      @question = question
    end

    def ready_pairs = ReadyPair::ALL
    delegate :asked?, to: :question

    def problem = question.problem || refusal&.reason

    def refusal
      lineup if lineup&.refused?
    end

    def pair
      return if problem || lineup.nil?

      @pair ||= Pair.new(lineup: lineup, newer_asset: question.asset, older_asset: question.asset)
    end

    private

    def lineup
      return if !asked? || question.problem

      @lineup ||= LineupService.call(newer: question.newer, older: question.older, assets: [question.asset])
    end
  end
end
