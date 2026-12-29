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

    # A user's own strategy bears the name of the well-known one that it is.
    def strategy_label
      known = rulebook ? RuleTemplate.with_rules_of(rulebook) : Classic.same_as(strategy_key, config)
      known&.name || StrategyRegistry.label_for(strategy_key)
    end

    # What it was tuned with, besides what is part of its recipe.
    def settings = StrategyRegistry.settings_for(strategy_key, config).except(*recipe&.own_numbers)

    # The only assets it may trade; empty for a whole category or every asset.
    def universe_symbols
      recipe&.symbols || []
    end

    # Those it picks from, without what it only falls back on.
    def listed_symbols
      recipe&.listed || []
    end

    def choices(assets)
      listed = listed_symbols
      listed.any? ? assets.select { |asset| listed.include?(asset.symbol) } : assets
    end

    private

    def recipe_is_valid
      written = recipe
      errors.merge!(written.errors) if written&.invalid?
    end
  end
end
