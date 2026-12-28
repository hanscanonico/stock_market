# frozen_string_literal: true

module Arena
  module Replay
    # One pass of an agent's rules through a market's days, from an empty book: what Arena::DailyJob#advance would do.
    class Walk
      attr_reader :skips

      def initialize(agent:, market:)
        @agent = agent
        @market = market
        @closed = []
        @skips = Hash.new(0)
      end

      def visit(day)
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

      # With the round still open, if there is one.
      def rounds
        @ledger ? [*@closed, RoundResult.from(@ledger.round)] : @closed
      end

      def points = EquityCurve.chain(rounds)

      def final_value
        @ledger.round.snapshots.last.total_value
      end

      private

      def open_round(day)
        # No agent: inverse_of would push the round onto agent.rounds, and saving the agent would then store it.
        round = Round.new(**Round.opening_attributes(horizon: @agent.horizon, on: day))
        @ledger = Ledger.new(round)
        rebalance(day)
      end

      def close_round
        @closed << RoundResult.from(@ledger.round)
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
end
