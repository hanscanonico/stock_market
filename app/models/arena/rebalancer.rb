# frozen_string_literal: true

module Arena
  # The rebalance rules both engines run (docs/adr/0013-arena-backtest-engine.md). Sells only past top_n + the
  # horizon's hysteresis band. Shares, fees and cash are USD; trade prices stay in the asset's native currency.
  class Rebalancer
    MAX_DAILY_MOVE_RATIO = 10
    MIN_DAILY_MOVE_RATIO = 1 / MAX_DAILY_MOVE_RATIO.to_r

    Skip = Struct.new(:asset, :side, :reason, :point, keyword_init: true)

    def initialize(agent:, ledger:, market:, on:, on_skip:)
      @agent = agent
      @ledger = ledger
      @market = market
      @on = on
      @on_skip = on_skip
    end

    def call
      to_sell, to_buy = plan

      assets = (to_sell.map(&:asset) + to_buy).uniq(&:id)
      @prices = @market.execution_prices(assets.map(&:id), on: @on)
      @rates = @market.usd_rates(assets.map(&:currency_or_usd).uniq, on: @on)

      sell(to_sell)
      buy(to_buy)
    end

    private

    def plan
      top_n = @agent.strategy.top_n
      ranked = ranked_assets(top_n + Arena::Calendar.hysteresis_band(@agent.horizon))
      target_ids = ranked.first(top_n).map(&:id) # the ideal book
      tolerated_ids = ranked.map(&:id)           # top_n + band: keep if already held

      open_positions = @ledger.open_positions

      to_sell = open_positions.reject { |position| tolerated_ids.include?(position.asset_id) }
      kept_ids = open_positions.map(&:asset_id) - to_sell.map(&:asset_id)
      to_buy_ids = (target_ids - kept_ids).first([top_n - kept_ids.size, 0].max)

      [to_sell, ranked.select { |asset| to_buy_ids.include?(asset.id) }]
    end

    def ranked_assets(depth)
      strategy = @agent.strategy
      universe = @market.universe(@agent, on: @on)
      window = @market.windows(universe, on: @on, rows: strategy.window_rows)
      strategy.score(window, @on).first(depth).pluck(:asset)
    end

    def sell(positions)
      positions.each do |position|
        point, rate = priced_asset(position.asset, side: "sell")
        next if point.nil?

        result = FeeSchedule.sell(shares: position.shares, close: point.close.to_d * rate,
                                  fees: fees_for(position.asset))
        @ledger.sell(position, price: point.close, proceeds: result.proceeds, fee: result.fee, on: @on)
      end
    end

    def buy(assets)
      return if assets.empty?

      cash = @ledger.cash
      return if cash <= 0

      per = cash / assets.size
      # Equal-weight across the whole top_n book, not just this run's buys — an
      # incremental refill is still one slot of a top_n-name book, not 100%.
      weight = (1.0 / @agent.strategy.top_n).round(4)
      assets.each do |asset|
        point, rate = priced_asset(asset, side: "buy")
        next if point.nil?

        usd_close = point.close.to_d * rate
        result = FeeSchedule.buy(cash: per, close: usd_close, fees: fees_for(asset))
        @ledger.buy(asset, shares: result.shares, price: point.close, usd_price: usd_close, cost: result.cost,
                           fee: result.fee, weight: weight, on: @on)
      end
    end

    def priced_asset(asset, side:)
      point = @prices[asset.id]
      reason = rejection(point)
      rate = @rates[asset.currency_or_usd]
      reason ||= "missing_fx_rate" if rate.nil?
      return [point, rate.to_d] if reason.nil?

      @on_skip.call(Skip.new(asset: asset, side: side, reason: reason, point: point))
      nil
    end

    def rejection(point)
      if point.nil? || point.close.nil? || point.close.to_d.zero? then "missing_price"
      elsif point.date < @on - UniverseService::MAX_STALENESS_DAYS then "stale_price"
      elsif implausible_move?(point) then "implausible_move"
      end
    end

    def implausible_move?(point)
      return false if point.prev_close.blank? || point.prev_close.to_d <= 0

      ratio = point.close.to_d / point.prev_close.to_d
      !ratio.between?(MIN_DAILY_MOVE_RATIO, MAX_DAILY_MOVE_RATIO)
    end

    def fees_for(asset)
      @agent.fee_schedule_for(asset.category)
    end
  end
end
