# frozen_string_literal: true

module Arena
  # Values the holdings of a round settled before settlement saved what each was worth, as near as the stored data
  # allows, then scales them to the value it settled at. See docs/adr/0054-what-decided-a-round.md.
  class SettledValuesService
    include Callable

    # Beyond this share of its stake, a round's holdings are left without a value rather than given a wrong one.
    MAX_GAP = BigDecimal("0.01")
    # A sale can be at a limit (docs/adr/0025-exit-limits.md), and 'buy' sorts first.
    RUN_PRICE = "(ARRAY_AGG(price ORDER BY side))[1]"

    def self.due
      Round.status_settled.where(id: Position.status_open.where(settled_usd_value: nil).select(:arena_round_id))
    end

    def initialize(round:)
      @round = round
    end

    def call
      positions = HoldingsService.call(round: @round)
      return if positions.empty? || positions.all?(&:settled_usd_value)

      values = values(positions)
      scale = scale(values.values.sum(0.to_d)) or return
      Position.transaction do
        values.each { |position, value| position.update_columns(settled_usd_value: (value * scale).round(2)) }
      end
    end

    private

    # The run that settled it bought at the prices of that moment, which a coin's close moves on from. Each holding
    # keeps the exchange rate it was bought at: some were bought before their currency was stored.
    def values(positions)
      settled_on = @round.snapshots.maximum(:date)
      quotes = StoredMarket.new.quotes(positions.map(&:asset).uniq, on: PricedDay.for(settled_on))
      run_prices = Trade.where(executed_on: settled_on, asset_id: positions.map(&:asset_id)).group(:asset_id)
                        .pluck(:asset_id, Arel.sql(RUN_PRICE)).to_h
      positions.index_with do |position|
        quote = quotes.fetch(position.asset_id)
        value(position, quote, run_prices[position.asset_id] || quote.close)
      end
    end

    def value(position, quote, close)
      return Valuation::Mark.new(position: position, quote: quote).usd_value if close.nil? || !position.entry_usd_price

      position.shares * close.to_d * position.entry_usd_price / position.entry_price
    end

    def scale(revalued)
      held = @round.final_value - @round.cash_balance
      return if (held - revalued).abs > @round.starting_cash * MAX_GAP

      revalued.zero? ? 1 : held / revalued
    end
  end
end
