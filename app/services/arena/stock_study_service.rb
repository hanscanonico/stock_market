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
        **record(run), **holding(run.equity.map(&:first)), created_at: Time.current }
    end

    def record(run)
      TradeRecord.of(run.rounds.flat_map(&:trades), days: run.equity.map(&:first).minmax).to_h
                 .slice(:closed_trades_count, :winning_trades_count, :days_invested_pct)
    end

    # The same for every strategy, as they all trade on the stock's own days.
    def holding(dates)
      @holding ||= Benchmark.series(dates, symbol: @symbol).then do |series|
        { holding_value: series.last.last.round(2), holding_max_drawdown_pct: EquityCurve.max_drawdown_pct(series) }
      end
    end
  end
end
