# frozen_string_literal: true

module Arena
  # A test that the site runs and renews for everyone to read: an Example or a Classic. Its #key finds the one stored
  # result, and its #form_params open the form on it.
  module ReadyMade
    extend ActiveSupport::Concern

    class_methods do
      # Those with a stored result, each with the day its prices run up to.
      def tested
        dates = Backtest.status_succeeded.where(example_key: all.map { |test| test.key[:example_key] }.uniq)
                        .pluck(:example_key, :example_symbol, :data_through).to_h { |*key, date| [key, date] }
        all.select { |test| dates.key?(test.key.values) }.index_with { |test| dates[test.key.values] }
      end
    end

    def result
      Backtest.status_succeeded.select("arena_backtests.*").with_last_trade.find_by(key)
    end

    def result_without_series = Backtest.status_succeeded.without_series.find_by(key)

    def due?
      stored = result_without_series
      stored.nil? || outdated?(stored) || stored.config != full_config
    end

    def full_config = StrategyRegistry.config_for(strategy_key, config)

    # What its renewal leaves to work out, in the job rather than for a visitor.
    def renewed; end

    private

    # A few assets replay in seconds, so the result follows every close.
    def outdated?(stored)
      newest = Asset.where(symbol: symbols).newest_price_date # the day a renewal runs up to
      newest.present? && (stored.data_through.nil? || stored.data_through < newest)
    end
  end
end
