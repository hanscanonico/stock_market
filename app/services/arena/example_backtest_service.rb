# frozen_string_literal: true

module Arena
  # Runs an example with what its form proposes to a visitor, and keeps one result for each.
  # The replay comes first, so a failed refresh leaves the last result in place.
  class ExampleBacktestService
    include Callable

    RUN = %w[strategy_key horizon config starts_on ends_on data_through through_latest fingerprint].freeze

    def initialize(example:)
      @example = example
    end

    def call
      proposed = proposed_backtest
      started_at = Time.current
      run = ReplayService.call(agent: proposed.agent, starts_on: proposed.starts_on, ends_on: proposed.data_through)
      Backtest.transaction do
        stored = Backtest.find_or_initialize_by(@example.key)
        stored.update!(started_at: started_at, **proposed.attributes.slice(*RUN))
        BacktestRecordingService.call(backtest: stored, run: run)
      end
    end

    private

    def proposed_backtest
      asked = @example.form_params
      form = BacktestForm.build(params: asked, viewer: nil)
      params = { strategy_key: form.selected_strategy_key, config: @example.config, horizon: form.selected_horizon,
                 starts_on: asked.fetch(:starts_on, form.starts_on), ends_on: form.ends_on,
                 frictionless: asked[:frictionless] }
      proposed = BacktestCreationService.call(user: User.new, params: params)
      return proposed if proposed.errors.empty?

      raise ArgumentError, "#{@example.key.values.compact.join(' on ')}: #{proposed.errors.full_messages.to_sentence}"
    end
  end
end
