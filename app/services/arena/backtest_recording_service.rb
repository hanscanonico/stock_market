# frozen_string_literal: true

module Arena
  # Stores a replay's rounds and summary on its backtest. Rerunnable: a re-run job replaces the rounds.
  class BacktestRecordingService
    include Callable

    def initialize(backtest:, run:)
      @backtest = backtest
      @run = run
    end

    def call
      results = summary
      Backtest.transaction do
        @backtest.rounds.delete_all
        BacktestRound.insert_all!(round_rows) if @run.rounds.any?
        @backtest.rounds.reset # delete_all left it loaded and empty, and the random dates read the new trades
        @backtest.update!(results.merge(status: "succeeded", finished_at: Time.current))
        @backtest.update!(RandomDatesService.call(@backtest)&.to_h || RandomDates.members.index_with(nil))
      end
    end

    private

    def round_rows
      @run.rounds.each_with_index.map do |round, index|
        value = round.final_value || round.snapshots.last&.last
        { arena_backtest_id: @backtest.id, position: index + 1, started_on: round.started_on, ends_on: round.ends_on,
          status: round.status, starting_cash: round.starting_cash, final_value: value,
          return_pct: round.return_pct || Backtest.return_pct(value, round.starting_cash), fees_paid: round.fees_paid,
          trades_count: round.trades_count, trades: round.trades.map { |trade| trade.to_h.as_json } }
      end
    end

    def summary
      results = { data_through: @run.data_through, skips: @run.skips, fees_paid: @run.rounds.sum(&:fees_paid) }
                .merge(equity_summary, round_summary, benchmark_summary, reference_summary, trade_summary)
      # From the series as stored, which the page draws the mix from again.
      results.merge(SameFall.new(fall_pct: results[:max_drawdown_pct], benchmark: results[:benchmark]).columns)
    end

    def benchmark_summary
      symbol = Benchmark.symbol_for(@backtest.agent)
      series = Benchmark.series(@run.equity.map(&:first), symbol: symbol)
      { benchmark_symbol: symbol, benchmark: series_json(series),
        benchmark_return_pct: Backtest.return_pct(series.last&.last),
        benchmark_max_drawdown_pct: EquityCurve.max_drawdown_pct(series) }
    end

    def reference_summary
      split = @run.even_split
      untouched = @run.untouched&.points.to_a
      untouched = [] if untouched == @run.equity # the mix never had to be brought back
      { even_split: series_json(split&.points.to_a), even_split_size: split&.size, untouched: series_json(untouched),
        late_starts: series_json(@run.late_starts), late_assets: @run.late_assets }
    end

    def series_json(series)
      series.map { |date, value| [date.iso8601, value.round(2).to_f] }
    end

    def equity_summary
      equity = @run.equity
      final_value = equity.last&.last
      { equity: series_json(equity), final_value: final_value&.round(2),
        total_return_pct: Backtest.return_pct(final_value), max_drawdown_pct: EquityCurve.max_drawdown_pct(equity) }
    end

    # Only for a run whose purchases are each sold as a whole: rounds of a fixed length end without selling, and a
    # strategy that sets the size of its holdings sells in part.
    def trade_summary
      whole = @backtest.continuous? && @run.rounds.any? && !@backtest.agent.strategy.scheduled?
      return TradeRecord.members.index_with(nil) unless whole

      days = @run.equity.map(&:first).minmax if @backtest.universe_symbols.one?
      TradeRecord.of(@run.rounds.flat_map(&:trades), days: days).to_h
    end

    def round_summary
      returns = counted_rounds.map(&:return_pct)
      { rounds_count: returns.size, winning_rounds_count: returns.count(&:positive?), best_round_pct: returns.max,
        worst_round_pct: returns.min, average_round_pct: returns.empty? ? nil : returns.sum / returns.size }
    end

    # Only the first round can open after its block's first trading day; later ones open on it.
    def counted_rounds
      settled = @run.settled_rounds
      settled.first && cut_at_start?(settled.first) ? settled.drop(1) : settled
    end

    def cut_at_start?(round)
      block_start = Calendar.window_for(round.horizon, round.started_on)[:started_on]
      Replay::Market.trading_days(block_start...round.started_on).exists?
    end
  end
end
