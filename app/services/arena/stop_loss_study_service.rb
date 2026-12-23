# frozen_string_literal: true

module Arena
  # Replays an example without a stop-loss and with each one. All of them read the same prices: a stored result
  # may have seen older ones, and would differ from a run whose stop-loss never acts.
  class StopLossStudyService
    include Callable

    def initialize(example:)
      @example = example
    end

    def call
      window = Backtest.status_succeeded.without_series.find_by(@example.key)
      return if window.nil?

      rows = [nil, *StopLossResult::LEVELS].map { |stop_loss| measure(stop_loss, window) }
      StopLossResult.transaction do
        StopLossResult.where(@example.key).delete_all
        StopLossResult.insert_all!(rows)
      end
    end

    private

    def measure(stop_loss, window)
      run = ReplayService.call(agent: agent(stop_loss), starts_on: window.starts_on, ends_on: window.data_through,
                               late_starts: false)
      equity = run.equity
      { **@example.key, stop_loss: stop_loss, starts_on: window.starts_on, data_through: run.data_through,
                        final_value: equity.last.last.round(2), max_drawdown_pct: EquityCurve.max_drawdown_pct(equity),
                        created_at: Time.current }
    end

    def agent(stop_loss)
      config = @example.config.merge("stop_loss" => stop_loss)
      Agent.new(strategy_key: "custom_rules", horizon: Agent::CONTINUOUS, public: true,
                config: StrategyRegistry.config_for("custom_rules", config))
    end
  end
end
