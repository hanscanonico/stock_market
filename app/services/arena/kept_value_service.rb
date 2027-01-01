# frozen_string_literal: true

module Arena
  # What a listed agent's settled round would have been worth had it kept what it held at the end of its first trading
  # day: its final value, less what the later trades changed. See docs/adr/0061-first-purchases-kept.md.
  class KeptValueService
    include Callable

    # Some pairs were bought and sold before their currency was stored, at a price taken as dollars. A sale's cash is
    # rounded to the cent, so its rate is 1 to within this.
    AS_DOLLARS = BigDecimal("0.0001")

    def self.due
      Round.status_settled.where(kept_value: nil, arena_agent_id: Agent.listed.select(:id))
           .where(id: Trade.select(:arena_round_id))
           .where.not(id: Position.status_open.where(settled_usd_value: nil).select(:arena_round_id))
    end

    def initialize(round:)
      @round = round
    end

    def call
      @trades = @round.trades.includes(:asset).order(:id).to_a
      return if @trades.empty? || holdings.any? { |position| position.settled_usd_value.nil? }

      first_day = @trades.map(&:executed_on).min
      later, first = @trades.partition { |trade| trade.executed_on > first_day }
      @round.update_columns(kept_value: kept_value(first, later.map(&:asset_id).uniq).round(2))
    end

    private

    # Costs of the first day count, and there is none at the end, as for the round itself.
    def kept_value(first, touched)
      held = held_at_end.values_at(*touched).compact.sum(0.to_d, &:value)
      @round.final_value - (@round.cash_balance - first.sum(&:cash_delta) - @round.starting_cash) - held +
        first_purchases(first.select { |trade| touched.include?(trade.asset_id) })
    end

    def first_purchases(trades)
      @first_day = trades.first&.executed_on
      openings = @round.positions.where(entry_date: @first_day).order(:id).group_by(&:asset_id)
      lots = trades.group_by(&:asset).map { |asset, bought| lot(asset, bought, openings[asset.id]&.first) }
      HoldingsService.restate(lots)
      Valuation.new(market: StoredMarket.new, on: settled_on).marks(lots).sum(0.to_d) { |mark| value(mark) }
    end

    # The shares and prices of the trades, restated from the close they were bought at.
    def lot(asset, trades, opening)
      shares = trades.sum { |trade| trade.side_buy? ? trade.shares : -trade.shares }
      price = trades.sum { |trade| trade.shares * trade.price } / trades.sum(&:shares)
      Position.new(asset: asset, shares: shares, entry_price: price, entry_priced_on: priced_on(asset, opening),
                   entry_usd_price: usd_price(opening, price, trades), status: "open")
    end

    # A top-up moves the opening position's day to its own: the first day's purchase was then at the newest close
    # stored for the day the run priced at.
    def priced_on(asset, opening)
      day = opening&.entry_priced_on
      return day unless day&.after?(@first_day)

      asset.asset_values.where(date: ..PricedDay.for(@first_day)).maximum(:date)
    end

    def usd_price(opening, price, trades)
      return opening.entry_usd_price * price / opening.entry_price if opening&.entry_usd_price

      trades.sum { |trade| -trade.cash_delta } / trades.sum(&:shares)
    end

    # A holding still there at the end is worth what settlement valued it at, share for share.
    def value(mark)
      held = held_at_end[mark.position.asset_id]
      return mark.position.shares * held.value / held.shares if held&.shares&.positive?

      return mark.usd_value unless mark.quote.close && sold_as_dollars?(mark.position.asset)

      mark.position.shares * mark.quote.close
    end

    # One no longer held was sold.
    def sold_as_dollars?(asset)
      sale = @trades.rfind { |trade| trade.asset_id == asset.id && trade.side_sell? }
      return false if asset.currency_or_usd == "USD" || !sale&.price&.positive?

      (((sale.cash_delta + sale.fee) / (sale.shares * sale.price)) - 1).abs < AS_DOLLARS
    end

    Held = Data.define(:shares, :value)

    def holdings = @holdings ||= HoldingsService.call(round: @round)

    def held_at_end
      @held_at_end ||= holdings.group_by(&:asset_id).transform_values do |positions|
        Held.new(shares: positions.sum(&:shares), value: positions.sum(&:settled_usd_value))
      end
    end

    def settled_on = PricedDay.for(@round.snapshots.maximum(:date) || @round.ends_on)
  end
end
