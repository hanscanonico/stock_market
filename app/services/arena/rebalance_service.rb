# frozen_string_literal: true

module Arena
  class RebalanceService
    include Callable

    def initialize(round:, on:)
      @round = round
      @on = on
      @agent = round.agent
    end

    def call
      # One locked transaction for closes, trades, buys and snapshot; no external I/O under the lock.
      # See docs/adr/0003-arena-execution-settlement.md.
      @round.with_lock do
        Rebalancer.new(agent: @agent, ledger: RoundLedger.new(@round), market: StoredMarket.new, on: @on,
                       on_skip: method(:report_skip)).call
        SnapshotService.call(round: @round, on: @on)
      end
    end

    private

    def report_skip(skip)
      Rails.logger.warn(
        "Arena::RebalanceService skipped #{skip.side} for #{skip.asset.symbol} " \
        "(round=#{@round.id}, reason=#{skip.reason})"
      )
      return unless Sentry.initialized?

      point = skip.point
      Sentry.capture_message(
        "Arena::RebalanceService skipped trade",
        level: :warning,
        extra: {
          round_id: @round.id, agent_slug: @agent.slug, symbol: skip.asset.symbol, side: skip.side,
          reason: skip.reason, close: point&.close, prev_close: point&.prev_close, price_date: point&.date, on: @on
        }
      )
    end
  end
end
