# frozen_string_literal: true

module Arena
  # How many of a round's 1,000 monkeys did worse than it (docs/adr/0046-arena-monkeys.md).
  MonkeyPlace = Data.define(:beaten) do
    def self.average(places)
      new(beaten: places.sum(&:beaten).fdiv(places.size).round) if places.any?
    end

    # In percent, floored so that "ahead of 95%" is never more than it beat, and to a tenth below 1%, where it isn't 0.
    def share = (beaten * 100.0 / Monkeys::DRAWS).floor(share_precision)

    def share_precision = beaten < Monkeys::ONE_PCT ? 1 : 0

    def standing
      if beaten == Monkeys::DRAWS then :all
      elsif beaten.zero? then :none
      else :some
      end
    end

    def verdict
      if beaten > Monkeys::HIGH then :above
      elsif beaten <= Monkeys::LOW then :below
      else :within
      end
    end
  end
end
