# frozen_string_literal: true

module Arena
  # A well-known mix, such as the 60/40.
  class ClassicPortfolio
    include Classic

    SECTION = "portfolios"
    STRATEGY = "fixed_mix"
    GUIDES = %w[portfolio-rebalancing asset-allocation-diversification].freeze

    def self.config_of(fields)
      parts = fields["parts"].map { |symbol, percent| { "symbol" => symbol, "percent" => percent } }
      { "mix" => parts, "rebalance" => "year" }
    end
    private_class_method :config_of
  end
end
