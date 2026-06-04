# frozen_string_literal: true

module Arena
  # Records (idempotently) the round's USD value on a date, for equity curves.
  class SnapshotService
    include Callable

    def initialize(round:, on:)
      @round = round
      @on = on
    end

    def call
      value = ValuationService.call(round: @round, on: @on)
      snapshot = @round.snapshots.find_or_initialize_by(date: @on)
      snapshot.update!(total_value: value)
      value
    end
  end
end
