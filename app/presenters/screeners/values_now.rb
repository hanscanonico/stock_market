# frozen_string_literal: true

module Screeners
  # Where the indicator of each match would stand if the day ended at the current price, and whether it still matches.
  class ValuesNow
    Now = Data.define(:value, :digits, :holds)

    # +list+ is a LiveQuotes::PriceList that holds the matches.
    def self.build(criteria:, list:) = new(criteria, list)

    def initialize(criteria, list)
      @criteria = criteria
      @followed = list.symbols.any? && LiveQuotes::Board.enabled? &&
                  list.prices.any? { |live| criteria.readable_in_session_of?(live.asset) }
      @days = followed? ? days_in_progress(list) : {}
    end

    # Whether these values come and go with the session.
    def followed? = @followed

    def for(asset)
      answer = answers[asset.id]
      Now.new(value: answer.value, digits: digits_of(answer.value), holds: answer.holds?) if answer&.value
    end

    # Enough that a value never reads as sitting on the threshold: 29.996, not 30.00.
    def digits_of(value)
      usual = value.zero? || value.abs >= 1 ? 2 : SmallNumber.decimals(value)
      (usual..8).find { |digits| value.round(digits) != @criteria.threshold } || usual
    end

    private

    def days_in_progress(list)
      list.prices.to_h { |live| [live.asset, live.day_in_progress] }.compact
          .select { |_asset, day| @criteria.readable_from?(day) }
    end

    def answers
      @answers ||= begin
        condition = @criteria.still_met
        pairs = @days.keys.map { |asset| [condition, asset] }
        Indicators::ConditionEvaluationService.answers(pairs, newest: @days.transform_keys(&:id))
                                              .transform_keys { |_condition, asset| asset.id }
      end
    end
  end
end
