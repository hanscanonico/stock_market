# frozen_string_literal: true

module Arena
  # Moves a round's basket toward the strategy's top-N picks with hysteresis: a
  # held position is sold only once it slips beyond the horizon's tolerance band
  # (top_n + band), and freed slots are refilled with the best non-held picks, all
  # fee-adjusted. This is the agent's cost-aware decision — it trades only when a
  # signal change is decisive enough to justify the churn, not on a calendar.
  # Naturally idempotent per (round, date): re-running with the same data leaves
  # the sticky membership unchanged, so no trades occur.
  class RebalanceService
    include Callable

    def initialize(round:, on:)
      @round = round
      @on = on
      @agent = round.agent
    end

    def call
      to_sell, to_buy = plan

      @prices = LatestPricesService.call(asset_ids: (to_sell.map(&:asset_id) + to_buy.map(&:id)).uniq, on: @on)
      sell(to_sell)
      buy(to_buy)

      SnapshotService.call(round: @round, on: @on)
    end

    private

    # The cost-aware decision: which holdings to sell and which picks to buy.
    def plan
      top_n = @agent.strategy.top_n
      ranked = ScoringService.call(agent: @agent, as_of: @on, depth: top_n + hysteresis_band).pluck(:asset)
      target_ids = ranked.first(top_n).map(&:id) # the ideal book
      tolerated_ids = ranked.map(&:id)           # top_n + band: keep if already held

      open_positions = @round.positions.status_open.includes(:asset).to_a

      # Sell only holdings that have fallen outside the tolerance band, then refill
      # the freed slots with the best non-held targets, keeping the book at top_n.
      to_sell = open_positions.reject { |position| tolerated_ids.include?(position.asset_id) }
      kept_ids = open_positions.map(&:asset_id) - to_sell.map(&:asset_id)
      to_buy_ids = (target_ids - kept_ids).first([top_n - kept_ids.size, 0].max)

      [to_sell, ranked.select { |asset| to_buy_ids.include?(asset.id) }]
    end

    def hysteresis_band
      Arena::Calendar.hysteresis_band(@agent.horizon)
    end

    def sell(positions)
      positions.each do |position|
        close = price_on(position.asset)
        next if close.nil?

        result = FeeSchedule.sell(shares: position.shares, close: close, fees: fees_for(position.asset))
        position.update!(status: "closed", exit_price: close, exit_date: @on)
        record_trade(asset: position.asset, side: "sell", shares: position.shares, price: close,
                     cash_delta: result.proceeds, fee: result.fee)
      end
    end

    def buy(assets)
      return if assets.empty?

      cash = (@round.cash_balance || 0).to_d
      return if cash <= 0

      per = cash / assets.size
      # Equal-weight across the whole top_n book, not just this run's buys — an
      # incremental refill is still one slot of a top_n-name book, not 100%.
      weight = (1.0 / @agent.strategy.top_n).round(4)
      assets.each do |asset|
        close = price_on(asset)
        next if close.nil? || close.to_d.zero?

        result = FeeSchedule.buy(cash: per, close: close, fees: fees_for(asset))
        @round.positions.create!(asset: asset, shares: result.shares, entry_price: close,
                                 entry_date: @on, weight: weight, status: "open")
        record_trade(asset: asset, side: "buy", shares: result.shares, price: close,
                     cash_delta: -result.cost, fee: result.fee)
      end
    end

    def record_trade(asset:, side:, shares:, price:, cash_delta:, fee:)
      @round.trades.create!(asset: asset, side: side, shares: shares, price: price,
                            cash_delta: cash_delta, fee: fee, executed_on: @on)
      @round.update!(
        cash_balance: (@round.cash_balance || 0) + cash_delta,
        fees_paid: @round.fees_paid + fee,
        trades_count: @round.trades_count + 1
      )
    end

    def fees_for(asset)
      @agent.fee_schedule_for(asset.category)
    end

    def price_on(asset)
      @prices[asset.id]
    end
  end
end
