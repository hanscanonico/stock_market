# frozen_string_literal: true

module Arena
  # Replays an example with other rules over the days of its own result. All the runs of a study read the same
  # prices: a stored result may have seen older ones, and would differ from a run that changes nothing.
  module ExampleStudy
    private

    def window
      return @window if defined?(@window)

      @window = Backtest.status_succeeded.without_series.find_by(@example.key)
    end

    def replay(config, starts_on: window.starts_on, ends_on: window.data_through)
      agent = Agent.new(strategy_key: "custom_rules", horizon: Agent::CONTINUOUS, public: true,
                        config: StrategyRegistry.config_for("custom_rules", config))
      ReplayService.call(agent: agent, starts_on: starts_on, ends_on: ends_on, late_starts: false)
    end

    def row(run, **fields)
      { **@example.key, **fields, starts_on: window.starts_on, data_through: run.data_through,
                                  final_value: run.equity.last.last.round(2), created_at: Time.current }
    end

    def store(results, rows)
      results.transaction do
        results.where(@example.key).delete_all
        results.insert_all!(rows)
      end
    end
  end
end
