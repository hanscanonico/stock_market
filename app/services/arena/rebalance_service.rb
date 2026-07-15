# frozen_string_literal: true

module Arena
  # Moves a round's basket toward the strategy's top-N picks with hysteresis: a
  # held position is sold only once it slips beyond the horizon's tolerance band
  # (top_n + band), and freed slots are refilled with the best non-held picks —
  # the agent trades only when a signal change justifies the churn, not on a
  # calendar. Idempotent per (round, date): same data, no trades. A failing
  # price/FX guard skips just that asset (logged + Sentry) and the round
  # continues.
  #
  # Execution is FX-correct: shares, fees, and cash_delta are USD, but
  # Position#entry_price/exit_price and Trade#price stay in the asset's native
  # currency (see Arena::Trade).
  class RebalanceService
    include Callable

    MAX_DAILY_MOVE_RATIO = 10
    MIN_DAILY_MOVE_RATIO = 1 / MAX_DAILY_MOVE_RATIO.to_r

    def initialize(round:, on:)
      @round = round
      @on = on
      @agent = round.agent
    end

    def call
      # The row lock serializes concurrent rebalances of the same round; the
      # transaction commits every position close, trade, refill buy, and snapshot
      # together, so a mid-rebalance failure can't mark a position closed but lose
      # its cash-crediting trade. Everything here reads the local DB — no external
      # I/O is held under the lock.
      @round.with_lock do
        to_sell, to_buy = plan

        assets = (to_sell.map(&:asset) + to_buy).uniq(&:id)
        @prices = ExecutionPricesService.call(asset_ids: assets.map(&:id), on: @on)
        @rates = Currencies::ConverterService.rates_to("USD", assets.map(&:currency_or_usd).uniq)

        sell(to_sell)
        buy(to_buy)

        SnapshotService.call(round: @round, on: @on)
      end
    end

    private

    def plan
      top_n = @agent.strategy.top_n
      ranked = ScoringService.call(agent: @agent, as_of: @on, depth: top_n + hysteresis_band).pluck(:asset)
      target_ids = ranked.first(top_n).map(&:id) # the ideal book
      tolerated_ids = ranked.map(&:id)           # top_n + band: keep if already held

      open_positions = @round.positions.status_open.includes(:asset).to_a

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
        priced = priced_asset(position.asset, side: "sell")
        next if priced.nil?

        point, rate = priced
        usd_close = point.close.to_d * rate
        result = FeeSchedule.sell(shares: position.shares, close: usd_close, fees: fees_for(position.asset))
        position.update!(status: "closed", exit_price: point.close, exit_date: @on)
        record_trade(asset: position.asset, side: "sell", shares: position.shares, price: point.close,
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
        priced = priced_asset(asset, side: "buy")
        next if priced.nil?

        point, rate = priced
        usd_close = point.close.to_d * rate
        result = FeeSchedule.buy(cash: per, close: usd_close, fees: fees_for(asset))
        @round.positions.create!(asset: asset, shares: result.shares, entry_price: point.close,
                                 entry_date: @on, weight: weight, status: "open")
        record_trade(asset: asset, side: "buy", shares: result.shares, price: point.close,
                     cash_delta: -result.cost, fee: result.fee)
      end
    end

    def priced_asset(asset, side:)
      point = @prices[asset.id]
      return skip(asset: asset, side: side, reason: "missing_price", point: point) if missing_price?(point)
      return skip(asset: asset, side: side, reason: "stale_price", point: point) if stale?(point)
      return skip(asset: asset, side: side, reason: "implausible_move", point: point) if implausible_move?(point)

      rate = @rates[asset.currency_or_usd]
      return skip(asset: asset, side: side, reason: "missing_fx_rate", point: point) if rate.nil?

      [point, rate.to_d]
    end

    def missing_price?(point)
      point.nil? || point.close.nil? || point.close.to_d.zero?
    end

    def stale?(point)
      point.date < @on - UniverseService::MAX_STALENESS_DAYS
    end

    def implausible_move?(point)
      return false if point.prev_close.blank? || point.prev_close.to_d <= 0

      ratio = point.close.to_d / point.prev_close.to_d
      !ratio.between?(MIN_DAILY_MOVE_RATIO, MAX_DAILY_MOVE_RATIO)
    end

    def skip(asset:, side:, reason:, point:)
      Rails.logger.warn(
        "Arena::RebalanceService skipped #{side} for #{asset.symbol} " \
        "(round=#{@round.id}, reason=#{reason})"
      )
      if Sentry.initialized?
        Sentry.capture_message(
          "Arena::RebalanceService skipped trade",
          level: :warning,
          extra: {
            round_id: @round.id, agent_slug: @agent.slug, symbol: asset.symbol, side: side, reason: reason,
            close: point&.close, prev_close: point&.prev_close, price_date: point&.date, on: @on
          }
        )
      end
      nil
    end

    def record_trade(asset:, side:, shares:, price:, cash_delta:, fee:)
      @round.record_trade!(asset: asset, side: side, shares: shares, price: price,
                           cash_delta: cash_delta, fee: fee, executed_on: @on)
    end

    def fees_for(asset)
      @agent.fee_schedule_for(asset.category)
    end
  end
end
