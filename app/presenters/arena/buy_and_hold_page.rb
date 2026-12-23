# frozen_string_literal: true

module Arena
  # The ready-made strategies on every US stock with ten years of prices, next to simply holding each one.
  class BuyAndHoldPage
    # What holding left, in times the money put in.
    GROUPS = { lost: 0.0...1.0, gained: 1.0...2.0, doubled: 2.0...4.0, soared: 4.0.. }.freeze
    TOP_PCT = 10

    Test = Data.define(:key, :symbol, :final_value, :drop, :invested_pct, :holding_value, :holding_drop) do
      # Both compared as shown.
      def beat? = final_value.round > holding_value.round
      def fell_less? = drop.round(1) > holding_drop.round(1)
      def lost? = final_value.round < Backtest::STAKE
      def times_held = holding_value.round / Backtest::STAKE.to_f
    end

    Group = Data.define(:name, :stocks, :beat_pct)
    Row = Data.define(:template, :beat_pct, :fell_less_pct, :median, :average, :lost_pct, :invested_pct)
    Holding = Data.define(:median, :average, :lost_pct)

    # Nil until most of the stocks are tested.
    def self.build
      results = StockResult.tests
      new(results) if results.any?
    end

    def initialize(results)
      @results = results
    end

    def total = tests.size
    def stocks = held.size
    def strategies = RuleTemplate.all.size
    def beat_pct = share(tests, &:beat?)
    def fell_less_pct = share(tests, &:fell_less?)
    def starts_on = @starts_on ||= @results.minimum(:starts_on)
    def data_through = @data_through ||= @results.maximum(:data_through)

    # The stocks that no strategy made more than holding.
    def unbeaten = tests.group_by(&:symbol).values.count { |own| own.none?(&:beat?) }

    def holding
      Holding.new(median: Median.of(held.map(&:holding_value)), average: average(held.map(&:holding_value)),
                  lost_pct: share(held) { |test| test.times_held < 1 })
    end

    # From the strategy that beat holding the most often.
    def rows = @rows ||= by_strategy.map { |template, own| row(template, own) }.sort_by { |row| -row.beat_pct }

    def groups
      GROUPS.filter_map do |name, times|
        own = tests.select { |test| times.cover?(test.times_held) }
        Group.new(name: name, stocks: own.uniq(&:symbol).size, beat_pct: share(own, &:beat?)) if own.any?
      end
    end

    # The part of holding's total gain that comes from its best stocks; nil unless holding them all made money.
    def top_share_pct
      gains = held.map { |test| test.holding_value - Backtest::STAKE }
      gains.max(top_stocks).sum * 100 / gains.sum if gains.sum.positive?
    end

    def top_stocks = (stocks * TOP_PCT / 100.0).ceil

    private

    def tests
      @tests ||= @results.pluck(:example_key, :example_symbol, :final_value, :max_drawdown_pct, :days_invested_pct,
                                :holding_value, :holding_max_drawdown_pct).map { |values| Test.new(*values) }
    end

    # One test for each stock, for what holding it made.
    def held = @held ||= tests.uniq(&:symbol)

    def by_strategy
      own = tests.group_by(&:key)
      RuleTemplate.all.index_with { |template| own.fetch(template.key) }
    end

    def row(template, own)
      values = own.map(&:final_value)
      Row.new(template: template, beat_pct: share(own, &:beat?), fell_less_pct: share(own, &:fell_less?),
              median: Median.of(values), average: average(values), lost_pct: share(own, &:lost?),
              invested_pct: Median.of(own.map(&:invested_pct)))
    end

    def share(tests, &) = tests.count(&) * 100.0 / tests.size
    def average(values) = values.sum / values.size
  end
end
