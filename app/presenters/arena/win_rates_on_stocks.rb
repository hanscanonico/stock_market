# frozen_string_literal: true

module Arena
  # Whether winning more often made more, over every US stock of the weekly study.
  class WinRatesOnStocks
    Side = Data.define(:total, :beat_pct, :lost_pct)

    # Null under the fewest trades that make a rate.
    OFTEN_SQL = Arel.sql(<<~SQL.squish)
      CASE WHEN closed_trades_count >= #{Backtest::MIN_CLOSED_TRADES} THEN winning_trades_count * 2 > closed_trades_count END
    SQL
    SIDE_SQL = [
      OFTEN_SQL, "COUNT(*)", "AVG((ROUND(final_value) > ROUND(holding_value))::int) * 100",
      "AVG((ROUND(final_value) < #{Backtest::STAKE})::int) * 100"
    ].map { |sql| Arel.sql(sql) }.freeze

    # Nil until most of the stocks are tested, some tests winning often and others not.
    def self.build
      rates = new(StockResult.tests)
      rates if rates.often && rates.seldom
    end

    def initialize(results)
      @results = results
    end

    # Counted by the database: the pages that only quote the answer never load the tests.
    def often = sides[true]
    def seldom = sides[false]
    def total = often.total + seldom.total
    def stocks = sides.values.sum(&:total) / RuleTemplate.all.size

    def starts_on = period.first
    def data_through = period.last

    delegate :bands, :calmer, to: :rates

    # From the strategy that wins the most often, each with its results on every stock.
    def strategies
      @strategies ||= tests.group_by(&:example_key).transform_values { |own| StrategyOnStocks.new(own) }
                           .select { |_, own| own.win_rate_pct }.sort_by { |_, own| -own.win_rate_pct }
                           .map { |key, own| [RuleTemplate.find(key), own] }
    end

    # The same whichever the strategy.
    def holding = strategies.first.last.holding

    private

    def sides
      @sides ||= @results.group(OFTEN_SQL).pluck(*SIDE_SQL).to_h { |often, *figures| [often, Side.new(*figures)] }
    end

    def period = @period ||= @results.period
    def tests = @tests ||= @results.to_a
    def rates = @rates ||= WinRates.new(tests)
  end
end
