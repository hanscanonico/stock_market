# frozen_string_literal: true

module Arena
  # Plays an agent's rounds over past days the way Arena::DailyJob#advance would, in memory and without writes.
  # See docs/adr/0013-arena-backtest-engine.md.
  class ReplayService
    include Callable

    def initialize(agent:, starts_on:, ends_on:)
      if StrategyRegistry.claude_keys.include?(agent.strategy_key)
        raise ArgumentError, "#{agent.strategy_key} decides through the API and cannot be replayed (ADR 0005)"
      end

      @agent = agent
      @starts_on = starts_on
      @ends_on = ends_on
      @rounds = []
      @skips = Hash.new(0)
    end

    def call
      @market = Replay::Market.new(agent: @agent, starts_on: @starts_on, ends_on: @ends_on)
      @market.trading_days.each { |day| advance(day) }
      close_round if @ledger
      Replay::Run.new(rounds: @rounds, skips: @skips, data_through: @market.trading_days.last)
    end

    private

    def advance(day)
      case Calendar.step(@agent.horizon, @ledger&.started_on, day)
      when :open then open_round(day)
      when :roll
        @ledger.round.apply_settlement(final_value: value_on(day))
        snapshot(day)
        close_round
        open_round(day)
      when :rebalance then rebalance(day)
      when :mark then snapshot(day)
      end
    end

    def open_round(day)
      # No agent: inverse_of would push the round onto agent.rounds, and saving the agent would then store it.
      round = Round.new(**Round.opening_attributes(horizon: @agent.horizon, on: day))
      @ledger = Replay::Ledger.new(round)
      rebalance(day)
    end

    def close_round
      @rounds << Replay::RoundResult.from(@ledger.round)
    end

    def rebalance(day)
      Rebalancer.new(agent: @agent, ledger: @ledger, market: @market, on: day,
                     on_skip: ->(skip) { @skips[skip.reason] += 1 }, on_stale_exit: ->(_exit) {}).call
      snapshot(day)
    end

    def snapshot(day)
      @ledger.snapshot(day, value_on(day))
    end

    def value_on(day)
      Valuation.new(market: @market, on: day).total(@ledger.open_positions, cash: @ledger.cash)
    end
  end
end
