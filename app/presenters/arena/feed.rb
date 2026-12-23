# frozen_string_literal: true

module Arena
  # What a feed reader is told of the Arena: each day's decisions of the Claude agents, and the rounds that finished.
  class Feed
    DAYS = 20
    ROUNDS_PER_HORIZON = 5
    # Without input_payload, the 11 kB that each decision was made from.
    RECENT = lambda do |scope, **|
      [nil, scope.select(:id, :arena_agent_id, :as_of, :status, :rationale).limit(DAYS).to_a]
    end

    # +decisions+ holds [agent page, decision] pairs, one per model.
    Day = Data.define(:date, :decisions, :updated_at)

    def self.build = new

    # Newest first; on the same day, the results come before the decisions.
    def entries
      @entries ||= (rounds.map { |round| [round.closed_on, 1, round] } + days.map { |day| [day.date, 0, day] })
                   .sort_by { |date, order, _| [date, order] }.reverse.map(&:last)
    end

    def updated_at
      entries.map(&:updated_at).max
    end

    private

    def days
      decided = agent_pages.flat_map { |page| page.decisions.map { |decision| [page, decision] } }
                           .select { |page, decision| turn_ends.key?([page.agent.id, decision.as_of]) }
      decided.group_by { |_, decision| decision.as_of }.map do |date, decisions|
        ends = decisions.map { |page, _| turn_ends.fetch([page.agent.id, date]) }
        Day.new(date: date, decisions: decisions, updated_at: ends.max)
      end.max_by(DAYS, &:date)
    end

    # A decision is written minutes before its trades: until the snapshot that ends the turn, it would read "No trade".
    def turn_ends
      @turn_ends ||= Snapshot.joins(:round)
                             .where(arena_rounds: { arena_agent_id: agent_pages.map { |page| page.agent.id } })
                             .where(date: agent_pages.flat_map { |page| page.decisions.map(&:as_of) }.uniq)
                             .group("arena_rounds.arena_agent_id", :date).maximum(:created_at)
    end

    def agent_pages
      @agent_pages ||= begin
        keys = StrategyRegistry.claude_keys
        Agent.active.listed.where(user_id: nil, strategy_key: keys, horizon: LeaderboardPage::DEFAULT_HORIZON)
             .sort_by { |agent| keys.index(agent.strategy_key) }
             .map { |agent| AgentPage.new(agent: agent, paginate: RECENT) }
      end
    end

    # The standings of a provisional round can still change.
    def rounds
      Agent::HORIZONS.flat_map { |horizon| FinishedRound.recent(horizon, limit: ROUNDS_PER_HORIZON) }
                     .reject(&:provisional?)
    end
  end
end
