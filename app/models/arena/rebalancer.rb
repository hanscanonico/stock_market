# frozen_string_literal: true

module Arena
  # The rebalance rules both engines run (docs/adr/0013-arena-backtest-engine.md). Sells only past top_n + the
  # horizon's hysteresis band. Shares, fees and cash are USD; trade prices stay in the asset's native currency.
  class Rebalancer
    Skip = Struct.new(:asset, :side, :reason, :point, keyword_init: true)
    StaleExit = Struct.new(:asset, :quote, keyword_init: true)

    def initialize(agent:, ledger:, market:, on:, on_skip:, on_stale_exit:)
      @agent = agent
      @ledger = ledger
      @market = market
      @on = on
      @on_skip = on_skip
      @on_stale_exit = on_stale_exit
    end

    def call
      cash_out(@ledger.open_positions.select { |position| AssetTakeover.closed(position.asset.symbol, on: @on) })
      exit_stale(@ledger.open_positions)

      to_sell, to_buy, cash_parts = plan
      quote_all(to_sell.map(&:asset) + to_buy)
      sell(to_sell)
      buy(to_buy, cash_parts)
    end

    private

    def quote_all(assets)
      @quotes = Quotes.new(market: @market, on: @on).for(assets.uniq(&:id))
    end

    # No fee: docs/adr/0016-cash-takeovers.md.
    def cash_out(positions)
      return if positions.empty?

      quote_all(positions.map(&:asset))
      positions.each do |position|
        quote = tradeable_quote(position.asset, side: "sell")
        next if quote.nil?

        @ledger.sell(position, price: quote.close, proceeds: position.shares * quote.usd_close, fee: 0.to_d, on: @on)
      end
    end

    # Stale while its category still quotes: delisted, not an outage. No fee: docs/adr/0017-stale-holdings-exit.md.
    def exit_stale(positions)
      return if positions.empty?

      quote_all(positions.map(&:asset))
      stale = positions.select { |position| stale_with_price?(@quotes.fetch(position.asset_id)) }
      return if stale.empty?

      quoting = universe.to_set(&:category)
      stale.select { |position| quoting.include?(position.asset.category) }.each do |position|
        quote = @quotes.fetch(position.asset_id)
        @ledger.sell(position, price: quote.close, proceeds: position.shares * quote.usd_close, fee: 0.to_d, on: @on)
        @on_stale_exit.call(StaleExit.new(asset: position.asset, quote: quote))
      end
    end

    def stale_with_price?(quote)
      quote.reason == "stale_price" && quote.usd_close.present?
    end

    def universe
      @universe ||= @market.universe(@agent, on: @on)
    end

    def plan
      top_n = @agent.strategy.top_n
      open_positions = @ledger.open_positions
      ranked = ranked_assets(top_n + Arena::Calendar.hysteresis_band(@agent.horizon), open_positions)
      target_ids = ranked.first(top_n).map(&:id) # the ideal book
      tolerated_ids = ranked.map(&:id)           # top_n + band: keep if already held

      to_sell = open_positions.reject { |position| tolerated_ids.include?(position.asset_id) }
      kept_ids = open_positions.map(&:asset_id) - to_sell.map(&:asset_id)
      free_slots = [top_n - kept_ids.size, 0].max
      to_buy_ids = (target_ids - kept_ids).first(free_slots)

      [to_sell, ranked.select { |asset| to_buy_ids.include?(asset.id) },
       @agent.strategy.cash_parts(buys: to_buy_ids.size, free_slots: free_slots)]
    end

    def ranked_assets(depth, open_positions)
      @agent.strategy.rank(universe, market: @market, on: @on, held_ids: open_positions.map(&:asset_id),
                                     opening: @ledger.round.started_on == @on).first(depth)
    end

    def sell(positions)
      positions.each do |position|
        next if AssetTakeover.closed(position.asset.symbol, on: @on) # cash_out has already tried it

        quote = tradeable_quote(position.asset, side: "sell")
        next if quote.nil?

        result = FeeSchedule.sell(shares: position.shares, close: quote.usd_close, fees: fees_for(position.asset))
        @ledger.sell(position, price: quote.close, proceeds: result.proceeds, fee: result.fee, on: @on)
      end
    end

    def buy(assets, cash_parts)
      return if assets.empty?

      cash = @ledger.cash
      return if cash <= 0

      per = cash / cash_parts
      # Equal-weight across the whole top_n book, not just this run's buys — an
      # incremental refill is still one slot of a top_n-name book, not 100%.
      weight = (1.0 / @agent.strategy.top_n).round(4)
      assets.each do |asset|
        quote = tradeable_quote(asset, side: "buy")
        next if quote.nil?

        result = FeeSchedule.buy(cash: per, close: quote.usd_close, fees: fees_for(asset))
        @ledger.buy(asset, shares: result.shares, price: quote.close, usd_price: quote.usd_close, cost: result.cost,
                           fee: result.fee, weight: weight, on: @on)
      end
    end

    def tradeable_quote(asset, side:)
      quote = @quotes.fetch(asset.id)
      return quote if quote.tradeable?(side)

      @on_skip.call(Skip.new(asset: asset, side: side, reason: quote.reason, point: quote.point))
      nil
    end

    def fees_for(asset)
      @agent.fee_schedule_for(asset.category)
    end
  end
end
