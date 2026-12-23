# frozen_string_literal: true

module Arena
  class ResultsPage
    RECENT_ROUNDS = 52

    def self.build(params:)
      new(params: params)
    end

    def initialize(params:)
      @params = params
    end

    def horizons
      Arena::Agent::HORIZONS
    end

    def selected_horizon
      horizons.find { |horizon| horizon == @params[:horizon] } || Agent::SHORTEST_HORIZON
    end

    def rounds
      @rounds ||= FinishedRound.recent(selected_horizon, limit: RECENT_ROUNDS)
    end

    def record
      @record ||= StrategyRecord.build(selected_horizon)
    end

    def first_end
      FinishedRound.running(selected_horizon).where(ends_on: Date.current..).minimum(:ends_on)
    end
  end
end
