# frozen_string_literal: true

module Arena
  # A well-known mix, such as the 60/40.
  class ClassicPortfolio
    include Classic

    SECTION = "portfolios"
    STRATEGY = "fixed_mix"
    REBALANCE = "year"
    GUIDES = %w[portfolio-rebalancing asset-allocation-diversification].freeze

    def self.recipe_of(fields)
      rows = fields["parts"].map { |symbol, percent| { "symbol" => symbol, "percent" => percent } }
      Mix.build("mix" => rows, "rebalance" => REBALANCE)
    end

    def config = recipe.to_config
  end
end
