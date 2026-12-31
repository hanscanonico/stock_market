# frozen_string_literal: true

module Arena
  # Mark-to-market at +settle_on+ with no synthetic liquidation fee: real trades were already charged. Each holding
  # keeps the value it was settled at, as no sale books it (docs/adr/0054-what-decided-a-round.md).
  class RoundSettlementService
    include Callable

    def initialize(round:, settle_on:)
      @round = round
      @settle_on = settle_on
    end

    def call
      marks = Valuation.new(market: StoredMarket.new, on: @settle_on).marks(HoldingsService.call(round: @round))
      benchmark_return_pct = @round.benchmark_return_pct_on(@settle_on)
      # Settlement and its closing snapshot commit together under the round lock,
      # so a crash can't leave a settled round without its final equity point.
      @round.with_lock do
        @round.benchmark_return_pct = benchmark_return_pct
        @round.settle!(final_value: Valuation.sum(marks, cash: @round.cash_balance))
        marks.each { |mark| mark.position.update_columns(settled_usd_value: mark.usd_value.round(2)) }
        SnapshotService.call(round: @round, on: @settle_on)
      end
      report_carried(marks.select(&:carried?))
      @round
    end

    private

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
