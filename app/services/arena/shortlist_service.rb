# frozen_string_literal: true

module Arena
  # The house analysts' top picks of the whole market, and the +also+ assets, as { asset => row }, by symbol. The
  # features come only from closes on or before as_of (RecentWindowService).
  class ShortlistService
    include Callable

    HOUSE_ANALYSTS = %i[momentum_5d oversold_rsi bollinger_breakout dog_of_week all_weather market_baseline].freeze
    PICKS_PER_ANALYST = 5
    RETURN_LOOKBACKS = { "return_1d" => 1, "return_5d" => 5, "return_20d" => 20, "return_60d" => 60 }.freeze
    RSI_PERIOD = 14
    VOLATILITY_LOOKBACK = 20
    MOVING_AVERAGE_PERIOD = 50

    def initialize(as_of:, also: [])
      @as_of = as_of
      @also = also
    end

    def call
      window = RecentWindowService.call(assets: UniverseService.call(as_of: @as_of), as_of: @as_of)
      flags = analyst_flags(window)
      listed = window.select { |asset, _| flags.key?(asset.id) }
      listed.merge!(RecentWindowService.call(assets: @also - listed.keys, as_of: @as_of))
      listed.sort_by { |asset, _| asset.symbol }.to_h { |asset, values| [asset, row(asset, values, flags[asset.id])] }
    end

    private

    def analyst_flags(window)
      HOUSE_ANALYSTS.each_with_object(Hash.new { |h, k| h[k] = [] }) do |key, flags|
        entry = StrategyRegistry.fetch(key)
        entry.klass.new(config: entry.defaults).score(window, @as_of).first(PICKS_PER_ANALYST)
             .each { |pick| flags[pick[:asset].id] << key }
      end
    end

    def row(asset, values, flagged_by)
      closes = values.map { |value| value.close.to_f }
      {
        "symbol" => asset.symbol, "name" => asset.processed_name, "category" => asset.category,
        "currency" => asset.currency_or_usd, "last_close_date" => values.last&.date&.iso8601,
        "last_close" => closes.last,
        **RETURN_LOOKBACKS.transform_values { |lookback| trailing_return(closes, lookback) },
        "rsi_14" => last_indicator(values, "rsi", RSI_PERIOD)&.round(2),
        "volatility_20d" => Strategies::AllWeather.volatility(closes.last(VOLATILITY_LOOKBACK + 1))&.round(4),
        "distance_from_sma_50" => distance_from_average(values, closes.last),
        "flagged_by" => flagged_by || []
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
  end
end
