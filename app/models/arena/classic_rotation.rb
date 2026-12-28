# frozen_string_literal: true

module Arena
  # A well-known rotation, such as dual momentum.
  class ClassicRotation
    include Classic

    SECTION = "rotations"
    STRATEGY = "rotation"
    GUIDES = %w[time-in-the-market-vs-timing-the-market backtest-trading-strategy].freeze

    def self.recipe_of(fields) = Rotation.build(fields)

    def config = { **recipe.to_config, "top_n" => recipe.places, "months" => recipe.months }
  end
end
