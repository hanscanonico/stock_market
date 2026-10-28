# frozen_string_literal: true

module Arena
  # What a Claude agent sees for one decision: the house analysts' top picks plus its holdings, with features
  # computed only from closes on or before as_of (RecentWindowService), and its portfolio context.
  class DecisionBriefService
    include Callable

    HOUSE_ANALYSTS = %i[momentum_5d oversold_rsi bollinger_breakout dog_of_week all_weather market_baseline].freeze
    PICKS_PER_ANALYST = 5
    RETURN_LOOKBACKS = { "return_1d" => 1, "return_5d" => 5, "return_20d" => 20, "return_60d" => 60 }.freeze
    RSI_PERIOD = 14
    VOLATILITY_LOOKBACK = 20
    MOVING_AVERAGE_PERIOD = 50

    Brief = Data.define(:payload, :assets_by_symbol, :max_picks)

    def initialize(agent:, as_of:)
      @agent = agent
      @as_of = as_of
    end

    def call
      window = RecentWindowService.call(assets: UniverseService.call(agent: @agent, as_of: @as_of), as_of: @as_of)
      flags = analyst_flags(window)
      candidates = window.select { |asset, _| flags.key?(asset.id) }
      candidates.merge!(RecentWindowService.call(assets: held_assets - candidates.keys, as_of: @as_of))

      rows = candidates.sort_by { |asset, _| asset.symbol }
                       .map { |asset, values| candidate_row(asset, values, flags[asset.id]) }
      Brief.new(payload: { "portfolio" => portfolio(candidates.keys), "candidates" => rows },
                assets_by_symbol: candidates.keys.index_by(&:symbol), max_picks: max_picks)
    end

    private

    def analyst_flags(window)
      HOUSE_ANALYSTS.each_with_object(Hash.new { |h, k| h[k] = [] }) do |key, flags|
        entry = StrategyRegistry.fetch(key)
        entry.klass.new(config: entry.defaults).score(window, @as_of).first(PICKS_PER_ANALYST)
             .each { |pick| flags[pick[:asset].id] << entry.label }
      end
    end

    def candidate_row(asset, values, flagged_by)
      closes = values.map { |value| value.close.to_f }
      {
        "symbol" => asset.symbol, "name" => asset.processed_name, "category" => asset.category,
        "currency" => asset.currency_or_usd, "last_close_date" => values.last&.date&.iso8601,
        "last_close" => closes.last,
        **RETURN_LOOKBACKS.transform_values { |lookback| trailing_return(closes, lookback) },
        "rsi_14" => last_indicator(values, "rsi", RSI_PERIOD)&.round(2),
        "volatility_20d" => Strategies::AllWeather.volatility(closes.last(VOLATILITY_LOOKBACK + 1))&.round(4),
        "distance_from_sma_50" => distance_from_average(values, closes.last),
        "flagged_by" => flagged_by || [],
        "holding" => holding_row(asset, closes.last)
      }
    end

    def trailing_return(closes, lookback)
      return if closes.size <= lookback

      base = closes[-(lookback + 1)]
      base.zero? ? nil : ((closes.last / base) - 1).round(4)
    end

    def last_indicator(values, kind, period)
      return if values.size <= period

      Indicators::SeriesResolverService.call(asset_values: values, kind: kind, period: period).compact.last&.to_f
    end

    def distance_from_average(values, close)
      average = last_indicator(values, "sma", MOVING_AVERAGE_PERIOD)
      return if average.nil? || average.zero? || close.nil?

      ((close / average) - 1).round(4)
    end

    def holding_row(asset, close)
      position = open_positions.find { |pos| pos.asset_id == asset.id }
      return if position.nil?

      entry = position.entry_price.to_f
      { "entry_price" => entry, "entry_date" => position.entry_date.iso8601,
        "unrealized_return" => entry.zero? || close.nil? ? nil : ((close / entry) - 1).round(4) }
    end

    def portfolio(assets)
      window = Calendar.window_for(@agent.horizon, round_started_on)
      {
        "as_of" => @as_of.iso8601, "horizon" => @agent.horizon,
        "round_started_on" => round_started_on.iso8601,
        "round_ends_on" => window[:ends_on]&.iso8601,
        "calendar_days_remaining" => window[:ends_on] && (window[:ends_on] - @as_of).to_i,
        "opening_new_round" => opening?,
        "cash_usd" => (opening? ? RoundOpeningService::STARTING_CASH : round.cash_balance).to_f.round(2),
        "top_n" => @agent.strategy.top_n, "hysteresis_band" => hysteresis_band, "max_picks" => max_picks,
        "fees_bps" => fees_by_category(assets)
      }
    end

    def fees_by_category(assets)
      assets.map(&:category).uniq.sort.index_with do |category|
        fees = @agent.fee_schedule_for(category)
        { "commission" => fees.commission_bps, "slippage" => fees.slippage_bps }
      end
    end

    def max_picks
      @agent.strategy.top_n + hysteresis_band
    end

    def hysteresis_band
      Calendar.hysteresis_band(@agent.horizon)
    end

    def opening?
      return @opening if defined?(@opening)

      @opening = @agent.opens_round_on?(@as_of)
    end

    def round
      @round ||= @agent.current_round
    end

    def round_started_on
      opening? ? @as_of : round.started_on
    end

    # A round that opens today starts flat: settlement liquidates the previous book first.
    def open_positions
      @open_positions ||= opening? ? [] : round.positions.status_open.includes(:asset).to_a
    end

    def held_assets
      open_positions.map(&:asset)
    end
  end
end
