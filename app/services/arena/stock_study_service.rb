# frozen_string_literal: true

module Arena
  # Replays every ready-made strategy on one stock, and measures holding it over the same days.
  class StockStudyService
    include Callable
    include ExampleStudy

    def initialize(symbol:, days: StockResult.window)
      @symbol = symbol
      @days = days
    end

    def call
      return unless priced_throughout?

      rows = RuleTemplate.all.map { |template| measure(template) }
      StockResult.transaction do
        StockResult.where(example_symbol: @symbol).delete_all
        StockResult.insert_all!(rows)
      end
    end

    private

    # Without it, holding the stock can't be measured.
    def priced_throughout? = Benchmark.series(@days.to_a, symbol: @symbol).any?

    def measure(template)
      run = replay(template.config.merge("symbols" => [@symbol]), starts_on: @days.first, ends_on: @days.last)
      { example_key: template.key, example_symbol: @symbol, starts_on: @days.first, data_through: run.data_through,
        final_value: run.equity.last.last.round(2), max_drawdown_pct: EquityCurve.max_drawdown_pct(run.equity),
        month_end_values: month_end_values(run.equity), **record(run), **holding(run.equity.map(&:first)),
        created_at: Time.current }
    end

    def record(run)
      TradeRecord.of(run.rounds.flat_map(&:trades), days: run.equity.map(&:first).minmax).to_h
                 .slice(:closed_trades_count, :winning_trades_count, :days_invested_pct)
    end

    # The same for every strategy, as they all trade on the stock's own days.
    def holding(dates)
      @holding ||= Benchmark.series(dates, symbol: @symbol).then do |series|
        { holding_value: series.last.last.round(2), holding_max_drawdown_pct: EquityCurve.max_drawdown_pct(series),
          holding_month_end_values: month_end_values(series) }
      end
    end

    # To the dollar, by way of the cents, as the pages round the final amount.
    def month_end_values(series) = EquityCurve.month_end_values(series).map { it.round(2).round }
  end
end
