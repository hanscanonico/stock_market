# frozen_string_literal: true

module Screeners
  # Where the indicator of each match would stand if the day ended at the current price, and whether it still matches.
  class ValuesNow
    Now = Data.define(:value, :digits, :holds)

    delegate :threshold, to: :@criteria

    # +list+ is a LiveQuotes::PriceList that holds the matches.
    def self.build(criteria:, list:) = new(criteria, list)

    def initialize(criteria, list)
      @criteria = criteria
      @followed = list.prices.any? { |live| criteria.readable_in_session_of?(live.asset) }
      @days = followed? ? days_in_progress(list) : {}
    end

    # Whether these values come and go with the session.
    def followed? = @followed

    # The price that has crossed the indicator is in the next column: all there is to say is that it crossed back.
    def price_crossing?
      @criteria.compare_kind == "price" && Indicators::Comparator.fetch(@criteria.comparator).crossing?
    end

    def for(asset)
      answer = answers[asset.id]
      return unless answer&.value

      Now.new(value: answer.value, digits: SmallNumber.decimals_beside(threshold, answer.value),
              holds: answer.holds?)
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
