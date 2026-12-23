# frozen_string_literal: true

module Arena
  # Replays an example without a limit and with each one.
  class StopLossStudyService
    include Callable
    include ExampleStudy

    def initialize(example:)
      @example = example
    end

    def call
      return if window.nil?

      store(StopLossResult, [{}, *StopLossResult::LIMITS.map { |limit| [limit].to_h }].map { |limit| measure(limit) })
    end

    private

    def measure(limit)
      run = replay(@example.config.merge("sell" => exits, **limit.stringify_keys))
      row(run, stop_loss: nil, trailing_stop: nil, **limit, max_drawdown_pct: EquityCurve.max_drawdown_pct(run.equity))
    end

    # In full, as a trailing stop would replace the default one: docs/adr/0025-exit-limits.md.
    def exits
      @example.config["sell"].presence || @example.config["buy"].map do |rule|
        rule.merge("comparator" => Indicators::Comparator.mirrored(rule["comparator"]))
      end
    end
  end
end
