# frozen_string_literal: true

module Arena
  # Replays an example without a limit and with each one.
  class ExitLimitStudyService
    include Callable
    include ExampleStudy

    def initialize(example:)
      @example = example
    end

    def call
      return if window.nil?

      store(ExitLimitResult, [{}, *ExitLimitResult::LIMITS.map { |limit| [limit].to_h }].map { |limit| measure(limit) })
    end

    private

    def measure(limit)
      run = replay(@example.config.merge("sell" => exits, **limit.stringify_keys))
      row(run, **ExitLimitResult::KINDS.index_with(nil), **limit,
               max_drawdown_pct: EquityCurve.max_drawdown_pct(run.equity))
    end

    # In full, as two of the limits would replace the default one: docs/adr/0025-exit-limits.md.
    def exits
      @example.config["sell"].presence || @example.config["buy"].map do |rule|
        rule.merge("comparator" => Indicators::Comparator.mirrored(rule["comparator"]))
      end
    end
  end
end
