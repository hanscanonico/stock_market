# frozen_string_literal: true

module Contests
  # Once the Arena has run on a contest's first close: the monkey's five, and Claude's. Both are kept, so that no later
  # change of the lists or of the agent draws them again (ADR 0069).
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

    # What it held at the last close before the first day, decided before the players lock, of what a player could
    # have picked too. An agent retired or holding none of it sits the contest out.
    def claude
      round = house_round or return []
      held = round.positions.where(entry_date: ..day_before).where("exit_date IS NULL OR exit_date > ?", day_before)
      Universe.assets.where(id: held.select(:asset_id)).order(:id).pluck(:id)
    end

    def day_before = NewYorkSession.last_trading_day(first_day - 1)

    def house_round
      agent = Arena::Agent.find_by(user_id: nil, strategy_key: Lineup::CLAUDE, horizon: "month")
      return unless agent

      agent.rounds.where(started_on: ..day_before).where("ends_on IS NULL OR ends_on >= ?", day_before)
           .order(started_on: :desc).first
    end
  end
end
