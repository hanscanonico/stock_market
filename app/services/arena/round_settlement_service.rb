# frozen_string_literal: true

module Arena
  # Closes a round: mark-to-market at +settle_on+ (no synthetic liquidation fee —
  # real trades were already charged), record final value / return, and snapshot.
  class RoundSettlementService
    include Callable

    def initialize(round:, settle_on:)
      @round = round
      @settle_on = settle_on
    end

    def call
      final_value = ValuationService.call(round: @round, on: @settle_on)
      @round.settle!(final_value: final_value)
      SnapshotService.call(round: @round, on: @settle_on)
      @round
    end
  end
end
