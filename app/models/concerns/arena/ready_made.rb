# frozen_string_literal: true

module Arena
  # A test that the site runs and renews for everyone to read: an Example or a ClassicPortfolio. Its #key finds the one
  # stored result, and its #form_params open the form on it.
  module ReadyMade
    def result
      Backtest.status_succeeded.select("arena_backtests.*").with_last_trade.find_by(key)
    end

    def due?
      stored = Backtest.status_succeeded.without_series.find_by(key)
      stored.nil? || outdated?(stored) || stored.config != StrategyRegistry.config_for(strategy_key, config)
    end

    private

    # A few assets replay in seconds, so the result follows every close.
    def outdated?(stored)
      newest = Asset.where(symbol: symbols).newest_price_date # the day a renewal runs up to
      newest.present? && (stored.data_through.nil? || stored.data_through < newest)
    end
  end
end
