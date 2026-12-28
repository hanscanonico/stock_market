# frozen_string_literal: true

module Arena
  # Plays an agent's rounds over past days the way Arena::DailyJob#advance would, in memory and without writes.
  # See docs/adr/0013-arena-backtest-engine.md.
  class ReplayService
    include Callable

    LATE_BY = [5, 10, 15, 20].freeze # days with prices
    LATE_STARTS_FROM = 250 # a shorter window would lose too much of itself to a late start

    def initialize(agent:, starts_on:, ends_on:, late_starts: true)
      if StrategyRegistry.claude_keys.include?(agent.strategy_key)
        raise ArgumentError, "#{agent.strategy_key} decides through the API and cannot be replayed (ADR 0005)"
      end

      @agent = agent
      @late_starts = late_starts
      @market = Replay::Market.new(agent: agent, starts_on: starts_on, ends_on: ends_on)
    end

    def call
      walk = walk_of(@agent)
      beside = comparisons
      late_assets = Replay::LateAssets.new(agent: @agent, market: @market)
      late_walks = (@late_starts ? late_days : []).index_with { walk_of(@agent) }
      days.each do |day|
        [walk, late_assets, *beside.values].each { |pass| pass.visit(day) }
        late_walks.each { |start, late_walk| late_walk.visit(day) if day >= start }
      end
      Replay::Run.new(rounds: walk.rounds, skips: walk.skips, data_through: days.last,
                      late_starts: late_walks.transform_values(&:final_value), late_assets: late_assets.to_a,
                      ready_on: late_assets.enough_on, **beside)
    end

    private

    def days = @market.trading_days

    def walk_of(agent)
      Replay::Walk.new(agent: agent, market: @market)
    end

    # What a strategy chose from its list, or what bringing a mix back to its percentages is worth.
    def comparisons
      mix = @agent.mix
      return { even_split: Replay::EvenSplit.new(market: @market, agent: @agent) } unless mix
      return {} unless mix.rebalances? && @agent.continuous? # each round of a fixed length starts from the percentages

      left_alone = { **@agent.config, "rebalance" => "never" }
      { untouched: walk_of(Agent.new(strategy_key: @agent.strategy_key, horizon: @agent.horizon, config: left_alone)) }
    end

    # The same choices from a few later days, to show how much of the result is the luck of the start. Rounds restart
    # anyway, a mix makes no choice, and the house strategies would rank the whole market again for each one.
    def late_days
      chooses = @agent.recipe && !@agent.mix
      @agent.continuous? && chooses && days.size >= LATE_STARTS_FROM ? days.values_at(*LATE_BY) : []
    end
  end
end
