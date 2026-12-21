# frozen_string_literal: true

module Arena
  # Mark-to-market at +settle_on+ with no synthetic liquidation fee: real trades were already charged.
  class RoundSettlementService
    include Callable

    def initialize(round:, settle_on:)
      @round = round
      @settle_on = settle_on
    end

    def call
      positions = @round.positions.status_open.includes(:asset).to_a
      marks = Valuation.new(market: StoredMarket.new, on: @settle_on).marks(positions)
      # Settlement and its closing snapshot commit together under the round lock,
      # so a crash can't leave a settled round without its final equity point.
      @round.with_lock do
        @round.benchmark_return_pct = benchmark_return_pct
        @round.settle!(final_value: Valuation.sum(marks, cash: @round.cash_balance))
        SnapshotService.call(round: @round, on: @settle_on)
      end
      report_carried(marks.select(&:carried?))
      @round
    end

    private

    def benchmark_return_pct
      Benchmark.new(from: @round.started_on, to: @settle_on).return_pct(from: @round.started_on, to: @settle_on)
    end

    def report_carried(marks)
      return if marks.empty?

      carried = marks.map do |mark|
        { symbol: mark.position.asset.symbol, reason: mark.quote.reason, priced_on: mark.quote.date }
      end
      Rails.logger.warn("Arena::RoundSettlementService settled round #{@round.id} on carried prices: #{carried}")
      return unless Sentry.initialized?

      Sentry.capture_message(
        "Arena round settled on carried prices",
        level: :warning, extra: { round_id: @round.id, agent_slug: @round.agent.slug, carried: carried }
      )
    end
  end
end
