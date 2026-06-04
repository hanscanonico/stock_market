# frozen_string_literal: true

module Arena
  # Ranks the settled rounds of one shared-calendar cohort (same horizon + window)
  # by return, writing rank 1..N.
  class RankingService
    include Callable

    def initialize(horizon:, started_on:)
      @horizon = horizon
      @started_on = started_on
    end

    def call
      Arena::Round
        .where(horizon: @horizon, started_on: @started_on, status: "settled")
        .order(return_pct: :desc)
        .each_with_index { |round, index| round.update_column(:rank, index + 1) } # rubocop:disable Rails/SkipsModelValidations
    end
  end
end
