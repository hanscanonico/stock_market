# frozen_string_literal: true

module Arena
  # What the ready-made strategies would have kept at other trading costs.
  class TradingCostsPage
    # In percent of each order.
    LEVELS = [0, 0.05, 0.1, 0.25, 0.5, 1].freeze
    SHOWN = 0.25
    STRATEGY_LEVELS = [0.05, 0.25, 0.5].freeze

    YEARS = 10
    YOUR_LEVELS = LEVELS.without(0, 1).freeze
    ORDERS_A_YEAR = [2, 12, 52, 250].freeze

    Level = Data.define(:cost_pct, :lost_pct, :beat)
    Row = Data.define(:template, :orders_a_year, :lost_pcts)

    # Nil until several tests traded.
    def self.build(singles = SingleAssetResults.build)
      page = new(singles)
      page if page.total > 1
    end

    # What a portfolio loses to costs over YEARS, in percent, when every order moves all of it.
    def self.lost_pct(cost_pct, orders_a_year) = 100 * (1 - ((1 - (cost_pct / 100.0))**(orders_a_year * YEARS)))

    def initialize(singles)
      @singles = singles
    end

    delegate :starts_on, :data_through, :counts, to: :@singles

    def total = tests.size
    def levels = @levels ||= LEVELS.map { |cost_pct| level(cost_pct) }
    def shown = levels.find { |level| level.cost_pct == SHOWN }
    def free = levels.first
    def symbols = tests.map(&:symbol).uniq

    # From the strategy that trades the least to the one that trades the most.
    def rows
      @rows ||= tests.group_by(&:key).map { |key, own| row(RuleTemplate.find(key), own) }.sort_by(&:orders_a_year)
    end

    # The test that lost the largest share of its money to the costs it paid.
    def costliest = tests.min_by(&:kept)
    def costliest_example = Example.find(costliest.key, costliest.symbol)

    private

    def tests = @tests ||= TradingCostsService.call

    def level(cost_pct)
      Level.new(cost_pct: cost_pct, lost_pct: median_loss(tests, cost_pct),
                beat: tests.count { |test| test.beat_holding_at?(cost_pct) })
    end

    def row(template, own)
      Row.new(template: template, orders_a_year: Median.of(own.map(&:orders_a_year)),
              lost_pcts: STRATEGY_LEVELS.map { |cost_pct| median_loss(own, cost_pct) })
    end

    def median_loss(own, cost_pct) = Median.of(own.map { |test| test.lost_pct_at(cost_pct) })
  end
end
