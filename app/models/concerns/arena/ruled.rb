# frozen_string_literal: true

module Arena
  # Agents and backtests whose strategy is the user's own rulebook, kept in their config.
  module Ruled
    extend ActiveSupport::Concern

    included do
      validate :rulebook_is_valid, on: :create # a chosen asset may stop trading while a backtest waits
    end

    def rulebook
      Rulebook.build(config) if StrategyRegistry.ruled?(strategy_key)
    end

    def universe_category
      rulebook&.category || StrategyRegistry.fetch(strategy_key).universe_category
    end

    # The only assets it may trade; empty for a whole category or every asset.
    def universe_symbols
      rulebook&.symbols || []
    end

    private

    def rulebook_is_valid
      book = rulebook
      errors.merge!(book.errors) if book&.invalid?
    end
  end
end
