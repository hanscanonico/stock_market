# frozen_string_literal: true

module Arena
  # The rebalance rules both engines run (docs/adr/0013-arena-backtest-engine.md). Sells only past top_n + the
  # horizon's hysteresis band. Shares, fees and cash are USD; trade prices stay in the asset's native currency.
  class Rebalancer
    Skip = Struct.new(:asset, :side, :reason, :point, keyword_init: true)
    StaleExit = Struct.new(:asset, :quote, keyword_init: true)
    MAX_WEEKDAYS_WAITED = 1 # a holiday; past it a feed has more likely stopped (docs/adr/0023-closed-markets.md)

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
      @agent.strategy.scheduled? ? follow_schedule(@ledger.open_positions) : follow_ranking(@ledger.open_positions)
    end

    private

    def follow_schedule(held)
      holdings = held.index_by(&:asset)
      return unless @agent.strategy.due?(@ledger.rebalanced_on, on: @on, since: @ledger.round.started_on,
                                                                held: holdings.keys, universe: universe)

      targets = @agent.strategy.targets(universe, market: @market, on: @on)
      return if targets.nil? || !settled_today?(holdings.keys | targets.keys)

      bring_back(holdings, targets)
      @ledger.rebalanced(@on)
    end

    # All or nothing: a price that isn't there yet, or can't be trusted, puts everything off to the next day. To stay in
    # cash is a choice too, for a day on which something it could have bought trades.
    def settled_today?(traded)
      watched = traded.presence || @agent.choices(universe)
      quote_all(watched)
      trading, closed = watched.partition { |asset| trades_today?(asset) }
      trading.any? && (traded.empty? || closed.empty?)
    end

    def bring_back(holdings, targets)
      worth = holdings.to_h { |asset, holding| [asset, holding.shares * @quotes.fetch(asset.id).usd_close] }
      orders = MixOrders.new(worth: worth, cash: @ledger.cash, targets: targets)

      orders.sales.each do |asset, part|
        holding = holdings.fetch(asset)
        sell_at(@quotes.fetch(asset.id), holding, shares: (holding.shares * part).round(8))
      end
      orders.purchases(cash: @ledger.cash).each do |asset, dollars|
        buy_at(@quotes.fetch(asset.id), asset, cash: dollars, weight: targets.fetch(asset), holding: holdings[asset])
      end
    end

    def follow_ranking(held)
      quote_all(held.map(&:asset))
      stopped = past_their_limits(held)
      rest(stopped)
      ranked = ranked_assets(held - stopped)
      leaving = held.reject { |position| ranked.include?(position.asset) }
      wanted = ranked.first(top_n) - held.map(&:asset)

      to_sell = leaving.reject { |position| closed_today?(position.asset) }
      sell(to_sell)
      refill(wanted, free_slots: [top_n - held.size + to_sell.size, 0].max)
    end

    def quote_all(assets)
      @quotes ||= {}
      missing = assets.uniq(&:id).reject { |asset| @quotes.key?(asset.id) }
      @quotes.merge!(@market.quotes(missing, on: @on)) if missing.any?
    end

    def past_their_limits(held)
      peaks = @agent.strategy.trails? ? @market.peaks(held, on: @on) : {}
      held.select { |position| limit_reached?(position, peaks[position]) }
    end

    def limit_reached?(position, peak)
      close = @quotes.fetch(position.asset_id).close
      trades_today?(position.asset) &&
        @agent.strategy.limit_reached?(paid: position.entry_price, close: close, peak: peak)
    end

    # docs/adr/0025-exit-limits.md
    def rest(stopped)
      asset_ids = @ledger.resting_ids | stopped.map(&:asset_id)
      @ledger.rest(@agent.strategy.resting_ids(asset_ids, universe, market: @market, on: @on))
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

    # No fee: docs/adr/0017-stale-holdings-exit.md.
    def exit_stale(positions)
      return if positions.empty?

      quote_all(positions.map(&:asset))
      positions.each do |position|
        quote = @quotes.fetch(position.asset_id)
        next unless stale_with_price?(quote) && UniverseService.market_quotes?(position.asset, as_of: @on)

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

    # Best first: the ideal book is the first top_n, and a holding may slip through the horizon's band. Quoted twice
    # as deep, so that the next pick can take the place of one whose prices stopped.
    def ranked_assets(held)
      depth = top_n + Arena::Calendar.hysteresis_band(@agent.horizon)
      ranking = @agent.strategy.rank(universe, market: @market, on: @on, held_ids: held.map(&:asset_id),
                                               opening: opening?)
                      .reject { |asset| @ledger.resting_ids.include?(asset.id) }.first(depth * 2)
      quote_all(ranking)
      ranking.reject { |asset| prices_stopped?(asset) }.first(depth)
    end

    def prices_stopped?(asset)
      @quotes.fetch(asset.id).weekdays_missed(@on) > MAX_WEEKDAYS_WAITED
    end

    # A pick whose market is closed keeps its place and its share of the cash until it opens.
    def refill(wanted, free_slots:)
      picks = wanted.first(free_slots)
      buy(picks.reject { |asset| closed_today?(asset) },
          @agent.strategy.cash_parts(buys: picks.size, free_slots: free_slots))
    end

    def top_n = @agent.strategy.top_n
    def opening? = @ledger.round.started_on == @on

    # No bar of its own that day. A round's first day trades at the last close (docs/adr/0023-closed-markets.md), unless
    # the pick was made after it.
    def closed_today?(asset)
      quote = @quotes.fetch(asset.id)
      opening? ? @agent.strategy.decided_after?(quote.date, on: @on) : !quote.priced_on?(@on)
    end

    def trades_today?(asset) = @quotes.fetch(asset.id).trusted? && !closed_today?(asset)

    def sell(positions)
      positions.each do |position|
        next if AssetTakeover.closed(position.asset.symbol, on: @on) # cash_out has already tried it

        quote = tradeable_quote(position.asset, side: "sell")
        next if quote.nil?

        sell_at(quote, position)
      end
    end

    def sell_at(quote, position, shares: position.shares)
      result = FeeSchedule.sell(shares: shares, close: quote.usd_close, fees: fees_for(position.asset))
      @ledger.sell(position, shares: shares, price: quote.close, proceeds: result.proceeds, fee: result.fee, on: @on)
    end

    def buy(assets, cash_parts)
      return if assets.empty?

      cash = @ledger.cash
      return if cash <= 0

      per = cash / cash_parts
      # Equal-weight across the whole top_n book, not just this run's buys — an
      # incremental refill is still one slot of a top_n-name book, not 100%.
      weight = (1.0 / top_n).round(4)
      assets.each do |asset|
        quote = tradeable_quote(asset, side: "buy")
        next if quote.nil?

        buy_at(quote, asset, cash: per, weight: weight)
      end
    end

    def buy_at(quote, asset, cash:, weight:, holding: nil)
      result = FeeSchedule.buy(cash: cash, close: quote.usd_close, fees: fees_for(asset))
      @ledger.buy(asset, holding: holding, shares: result.shares, price: quote.close, usd_price: quote.usd_close,
                         cost: result.cost, fee: result.fee, weight: weight, on: @on, priced_on: quote.date)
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
