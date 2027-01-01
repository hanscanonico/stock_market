# frozen_string_literal: true

module Arena
  # The ready-made strategies on every US stock with ten years of prices, next to simply holding each one.
  class BuyAndHoldPage
    # What holding left, in times the money put in.
    GROUPS = { lost: 0.0...1.0, gained: 1.0...2.0, doubled: 2.0...4.0, soared: 4.0.. }.freeze
    TOP_PCT = 10
    # In percent of the tests that did better than holding.
    VERDICTS = { rarely: 0...25, sometimes: 25...50, often: 50.. }.freeze

    Test = Data.define(:key, :symbol, :final_value, :drop, :invested_pct, :holding_value, :holding_drop,
                       :same_fall_value, :days) do
      # Both compared as shown.
      def beat? = final_value.round > holding_value.round
      def fell_less? = drop > holding_drop
      def lost? = final_value.round < Backtest::STAKE
      def times_held = holding_value.round / Backtest::STAKE.to_f
      def same_fall_due? = same_fall_value.nil? && holding_drop.negative? && fell_less?

      def same_fall_verdict
        SameFall.verdict(value: final_value, held_value: holding_value, fall_pct: drop, held_fall_pct: holding_drop,
                         mix_value: same_fall_value, days: days)
      end
    end

    Group = Data.define(:name, :stocks, :beat_pct)
    Row = Data.define(:template, :beat_pct, :fell_less_pct, :median, :average, :lost_pct, :invested_pct)
    Holding = Data.define(:median, :average, :lost_pct)
    WithInterest = Data.define(:rate, :beat_pct, :idlest, :median)

    CASH_RATE_SYMBOL = "^IRX" # 13-week Treasury bills, quoted in percent a year

    COUNTS_SQL = [
      "COUNT(*)", "COUNT(DISTINCT example_symbol)", "COUNT(*) FILTER (WHERE ROUND(final_value) > ROUND(holding_value))"
    ].map { |sql| Arel.sql(sql) }.freeze

    DAYS_SQL = Arel.sql("data_through - starts_on")

    # Nil until most of the stocks are tested.
    def self.build(results = StockResult.tests)
      page = new(results)
      page if page.total.positive?
    end

    def initialize(results)
      @results = results
    end

    # The pages that only quote the answer never load the tests.
    def total = counts[0]
    def stocks = counts[1]
    def beat_pct = counts[2] * 100.0 / total
    def verdict = VERDICTS.find { |_, share| share.cover?(beat_pct) }.first
    def strategies = RuleTemplate.all.size
    def pairs = StrategyPair::ALL
    def starts_on = period.first
    def data_through = period.last

    def fell_less_pct = share(tests, &:fell_less?)

    # Of the tests with a smaller worst drop, those that paid for it with a smaller final amount.
    def calm_cost_pct
      calmer = tests.select(&:fell_less?)
      share(calmer) { |test| test.final_value.round < test.holding_value.round } if calmer.any?
    end

    # Of the tests that made less than holding and fell less, those that did better than the mix of the stock and cash
    # that fell as much; nil until each has its mix.
    def same_fall_beat_pct
      return if tests.any?(&:same_fall_due?)

      verdicts = tests.filter_map(&:same_fall_verdict)
      share(verdicts) { |verdict| verdict == :ahead } if verdicts.any?
    end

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

    # An estimate: the money out of the market earns the period's average short-term rate. Nil without that rate.
    def with_interest
      return unless cash_rate

      idlest = rows.min_by(&:invested_pct)
      idle = tests.select { |test| test.key == idlest.template.key }
      WithInterest.new(rate: cash_rate, beat_pct: share(tests) { |test| earned(test).round > test.holding_value.round },
                       idlest: idlest, median: Median.of(idle.map { |test| earned(test) }))
    end

    private

    def counts = @counts ||= @results.pick(*COUNTS_SQL) || [0, 0, 0]

    def period = @period ||= @results.period

    def cash_rate
      return @cash_rate if defined?(@cash_rate)

      rates = Assets::Value.joins(:asset).where(assets: { symbol: CASH_RATE_SYMBOL })
      @cash_rate = rates.where(date: starts_on..data_through).average(:close)&.to_f
    end

    def earned(test)
      idle_years = (data_through - starts_on).to_i / 365.25 * (100 - test.invested_pct.to_f) / 100
      test.final_value.to_f * ((1 + (cash_rate / 100))**idle_years)
    end

    def tests
      @tests ||= @results.pluck(:example_key, :example_symbol, :final_value, :max_drawdown_pct, :days_invested_pct,
                                :holding_value, :holding_max_drawdown_pct, :same_fall_value, DAYS_SQL)
                         .map { |values| Test.new(*values) }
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
