# frozen_string_literal: true

module Contests
  # Once the Arena has run on a contest's first close: the monkey's five, and what Claude's one-month agent held then.
  # Both are kept, so that no later change of the lists or of the agent draws them again (ADR 0069).
  class LineupService
    include Callable

    def self.due(ran_on)
      return Contest.none unless ran_on

      Contest.where(starts_on: ..ran_on).where(monkey_asset_ids: nil).or(Contest.where(starts_on: ..ran_on,
                                                                                       claude_asset_ids: nil))
    end

    def initialize(contest)
      @contest = contest
    end

    def call
      @contest.update!(monkey_asset_ids: @contest.monkey_asset_ids || monkey,
                       claude_asset_ids: @contest.claude_asset_ids || claude)
    end

    private

    def first_day = @contest.starts_on

    # Seeded by the contest's number, so that the same contest always meets the same monkey.
    def monkey
      pool = Universe.monkey_pool(first_day).pluck(:id)
      pool.size < ContestPlayer::PICKS ? [] : pool.sample(ContestPlayer::PICKS, random: Random.new(@contest.id))
    end

    # Only what it bought before the first day, as the players picked before its open, and what a player could have
    # picked too. An agent retired or holding none of it sits the contest out.
    def claude
      round = house_round or return []
      held = round.positions.where(entry_date: ...first_day).where("exit_date IS NULL OR exit_date > ?", first_day)
      Universe.assets.where(id: held.select(:asset_id)).order(:id).pluck(:id)
    end

    def house_round
      agent = Arena::Agent.find_by(user_id: nil, strategy_key: Lineup::CLAUDE, horizon: "month")
      return unless agent

      agent.rounds.where(started_on: ..first_day, ends_on: first_day..).order(started_on: :desc).first
    end
  end
end
