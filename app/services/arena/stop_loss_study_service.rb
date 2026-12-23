# frozen_string_literal: true

module Arena
  # Replays an example without a limit and with each one. All of them read the same prices: a stored result
  # may have seen older ones, and would differ from a run whose limit never acts.
  class StopLossStudyService
    include Callable

    def initialize(example:)
      @example = example
    end

    def call
      window = Backtest.status_succeeded.without_series.find_by(@example.key)
      return if window.nil?

      rows = [{}, *StopLossResult::LIMITS.map { |limit| [limit].to_h }].map { |limit| measure(limit, window) }
      StopLossResult.transaction do
        StopLossResult.where(@example.key).delete_all
        StopLossResult.insert_all!(rows)
      end
    end

    private

    def measure(limit, window)
      run = ReplayService.call(agent: agent(limit), starts_on: window.starts_on, ends_on: window.data_through,
                               late_starts: false)
      equity = run.equity
      { **@example.key, stop_loss: nil, trailing_stop: nil, **limit, created_at: Time.current,
                        starts_on: window.starts_on, data_through: run.data_through,
                        final_value: equity.last.last.round(2), max_drawdown_pct: EquityCurve.max_drawdown_pct(equity) }
    end

    def agent(limit)
      config = @example.config.merge("sell" => exits, **limit.stringify_keys)
      Agent.new(strategy_key: "custom_rules", horizon: Agent::CONTINUOUS, public: true,
                config: StrategyRegistry.config_for("custom_rules", config))
    end

    # In full, as a trailing stop would replace the default one: docs/adr/0025-exit-limits.md.
    def exits
      @example.config["sell"].presence || @example.config["buy"].map do |rule|
        rule.merge("comparator" => Indicators::Comparator.mirrored(rule["comparator"]))
      end
    end
  end
end
