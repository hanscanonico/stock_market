# frozen_string_literal: true

module Arena
  # Agents and backtests whose strategy can be the user's own Recipe, kept in their config.
  module Ruled
    extend ActiveSupport::Concern

    included do
      validate :recipe_is_valid, on: :create # a chosen asset may stop trading while a backtest waits
    end

    def recipe = StrategyRegistry.recipe_in(config, key: strategy_key)
    def rulebook = (recipe if StrategyRegistry.ruled?(strategy_key))
    def mix = (recipe if StrategyRegistry.mixed?(strategy_key))

    def universe_category
      rulebook&.category || StrategyRegistry.fetch(strategy_key).universe_category
    end

    # The only assets it may trade; empty for a whole category or every asset.
    def universe_symbols
      recipe&.symbols || []
    end

    private

    def recipe_is_valid
      written = recipe
      errors.merge!(written.errors) if written&.invalid?
    end
  end
end
