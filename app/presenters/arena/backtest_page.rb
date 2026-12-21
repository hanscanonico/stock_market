# frozen_string_literal: true

module Arena
  class BacktestPage
    ROUNDS_PER_PAGE = 25
    FIRST_PAGE = ->(scope) { [nil, scope.limit(ROUNDS_PER_PAGE).to_a] }

    def self.build(token:, ability:, viewer: nil, paginate: FIRST_PAGE)
      new(backtest: Backtest.find_by!(token: token), viewer: viewer, ability: ability, paginate: paginate)
    end

    def initialize(backtest:, viewer:, ability:, paginate:)
      @backtest = backtest
      @viewer = viewer
      @ability = ability
      @paginate = paginate
    end

    attr_reader :backtest

    delegate :status_succeeded?, :finished?, :starts_on, :ends_on, :data_through, :final_value, :total_return_pct,
             :rounds_count, :best_round_pct, :worst_round_pct, :fees_paid, :strategy_label, :frictionless?,
             :benchmark_symbol, :settings, to: :@backtest

    def owner?
      @viewer.present? && @viewer.id == @backtest.user_id
    end

    def failed?
      @backtest.status_failed? || @backtest.stalled?
    end

    def running?
      !finished? && !@backtest.stalled?
    end

    # Averages and win rates over a handful of rounds mislead, as on the leaderboard (STO-91).
    def averages?
      rounds_count.to_i >= LeaderboardPage::MIN_SETTLED_ROUNDS
    end

    def min_rounds_for_averages
      LeaderboardPage::MIN_SETTLED_ROUNDS
    end

    def win_rate_pct
      return if rounds_count.to_i.zero?

      @backtest.winning_rounds_count * 100.0 / rounds_count
    end

    def average_round_pct
      @backtest.average_round_pct if averages?
    end

    def skipped_trades
      @backtest.skips.values.sum
    end

    def chart_data
      lines = [LineChart.line(strategy_label, @backtest.equity.map(&:last))]
      lines << LineChart.benchmark(benchmark_label, @backtest.benchmark.map(&:last)) if benchmark?
      LineChart.payload(@backtest.equity.map { |date, _| Date.iso8601(date) }, lines)
    end

    def benchmark?
      @backtest.benchmark.any?
    end

    def benchmark_label
      I18n.t("arena.backtests.summary.benchmark", symbol: benchmark_symbol)
    end

    def benchmark_note
      return if benchmark? || benchmark_symbol.blank?

      I18n.t("arena.backtests.summary.no_benchmark", symbol: benchmark_symbol, date: I18n.l(starts_on, format: :long))
    end

    def benchmark_final_value
      @backtest.benchmark.last&.last
    end

    def benchmark_return_pct
      Backtest.return_pct(benchmark_final_value)
    end

    def chart_options
      LineChart.options(LineChart::MONEY, y_axis: { type: "logarithmic" }) # compounding spans decades
    end

    def rounds
      paginated_rounds.last
    end

    def rounds_pagy
      paginated_rounds.first
    end

    # Only a run that went to the newest bar: re-running a window that ended in the past would change the window.
    def rerun_params
      return unless owner? && finished? && @backtest.through_latest && @ability.can?(:create, Backtest)

      newest = UniverseService.candidates(@backtest.agent).newest_price_date
      agent_settings.merge(starts_on: starts_on.iso8601) if newest && data_through && newest > data_through
    end

    def enter_arena_params
      return unless owner? && status_succeeded? && @ability.can?(:create, Agent)

      agent_settings.merge(public: frictionless? ? "0" : "1")
    end

    private

    def agent_settings
      { strategy_key: @backtest.strategy_key, horizon: @backtest.horizon, config: @backtest.settings,
        frictionless: (frictionless? ? "1" : nil) }.compact
    end

    def paginated_rounds
      @paginated_rounds ||= @paginate.call(@backtest.rounds)
    end
  end
end
