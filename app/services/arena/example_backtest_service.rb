# frozen_string_literal: true

module Arena
  # Runs a ready-made strategy with what its form proposes to a visitor, and keeps one result per strategy.
  # The replay comes first, so a failed refresh leaves the last result in place.
  class ExampleBacktestService
    include Callable

    REFRESH_AFTER = 6.days # the job runs daily, so each result is renewed once a week
    RUN = %w[strategy_key horizon config starts_on ends_on data_through through_latest fingerprint].freeze

    def self.due?(template)
      example = template.example
      example.nil? || example.finished_at < REFRESH_AFTER.ago || example.config != config_of(template)
    end

    def self.config_of(template)
      StrategyRegistry.config_for("custom_rules", template.config)
    end

    def initialize(template:)
      @template = template
    end

    def call
      proposed = proposed_backtest
      started_at = Time.current
      run = ReplayService.call(agent: proposed.agent, starts_on: proposed.starts_on, ends_on: proposed.data_through)
      Backtest.transaction do
        example = Backtest.find_or_initialize_by(example_key: @template.key)
        example.update!(started_at: started_at, **proposed.attributes.slice(*RUN))
        BacktestRecordingService.call(backtest: example, run: run)
      end
    end

    private

    def proposed_backtest
      form = BacktestForm.build(params: { template: @template.key }, viewer: nil)
      params = { strategy_key: form.selected_strategy_key, config: @template.config, horizon: form.selected_horizon,
                 starts_on: form.starts_on, ends_on: form.ends_on }
      proposed = BacktestCreationService.call(user: User.new, params: params)
      return proposed if proposed.errors.empty?

      raise ArgumentError, "#{@template.key}: #{proposed.errors.full_messages.to_sentence}"
    end
  end
end
