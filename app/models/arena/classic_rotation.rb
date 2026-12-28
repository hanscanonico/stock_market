# frozen_string_literal: true

module Arena
  # A well-known rotation, such as dual momentum.
  class ClassicRotation
    include Classic

    SECTION = "rotations"
    STRATEGY = "rotation"
    GUIDES = %w[time-in-the-market-vs-timing-the-market backtest-trading-strategy].freeze
  end
end
