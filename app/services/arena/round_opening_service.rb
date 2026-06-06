# frozen_string_literal: true

module Arena
  # Opens a fresh round for an agent on a given date and runs the initial
  # allocation. Shared by Arena::DailyJob (daily orchestration) and agent
  # creation (private agents start immediately). Returns the new round.
  class RoundOpeningService
    include Callable

    STARTING_CASH = 100_000

    def initialize(agent:, on:)
      @agent = agent
      @on = on
    end

    def call
      window = Arena::Calendar.window_for(@agent.horizon, @on)
      # Atomic: if the initial allocation fails, roll back the round too rather
      # than leaving an empty open round that won't fill until the next turn.
      @agent.rounds.transaction do
        round = @agent.rounds.create!(
          horizon: @agent.horizon, started_on: @on, ends_on: window[:ends_on],
          starting_cash: STARTING_CASH, cash_balance: STARTING_CASH, status: "open"
        )
        Arena::RebalanceService.call(round: round, on: @on)
        round
      end
    end
  end
end
