# frozen_string_literal: true

module Arena
  # A trading idea most people have heard of, tested on an asset they know. On the home page, a visitor changes either.
  class TestedIdea
    include BesideHolding

    IDEAS = %w[dip_in_uptrend golden_cross 200_day_average rsi_30_70].freeze
    ASSETS = %w[AAPL NVDA SPY BTC-USD].freeze
    FRAME = "tested_idea"

    attr_reader :example, :test

    delegate :symbol, :asset_in_text, :path_params, to: :example
    delegate :key, :name, to: "example.template"

    # Nil until that test has run, and for those that the page doesn't offer.
    def self.build(example = Example.find(IDEAS.first, ASSETS.first))
      return unless example && IDEAS.include?(example.template.key) && ASSETS.include?(example.symbol)

      test = example.result
      new(example: example, test: test) if test&.benchmark_value
    end

    def initialize(example:, test:)
      @example = example
      @test = test
    end

    # The tests one step away: another idea on the same asset, or the same idea on another asset.
    def ideas = tested(IDEAS.map { |key| [key, symbol] })
    def assets = tested(ASSETS.map { |symbol| [key, symbol] })

    def verdict
      return :beat if test.beat_holding?

      test.lost? ? :lost : :behind
    end

    def stance = Stance.after(test.last_trade)

    private

    def tested(pairs)
      stored = Backtest.single_asset_tests.where.not(benchmark_return_pct: nil).pluck(:example_key, :example_symbol)
      (pairs & stored).map { |pair| Example.find(*pair) }
    end
  end
end
