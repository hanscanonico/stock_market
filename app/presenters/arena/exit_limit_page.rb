# frozen_string_literal: true

module Arena
  # Every stored test with one kind of limit, next to the same test without it.
  class ExitLimitPage
    # The level that the headline and the grid are about, in percent.
    SHOWN = { stop_loss: 10, trailing_stop: 10, take_profit: 20 }.freeze

    Pair = Data.define(:limited, :plain) do
      def change = limited.became - plain.became
      def changed? = !change.zero?
      def change_pct = change * 100.0 / plain.became
      def example = Example.find(plain.example_key, plain.example_symbol)
      def fell_less? = drop_change.positive?
      def fell_more? = drop_change.negative?

      private

      def drop_change = limited.max_drawdown_pct.round(1) - plain.max_drawdown_pct.round(1)
    end

    Level = Data.define(:percent, :pairs) do
      def total = pairs.size
      def more = pairs.count { |pair| pair.change.positive? }
      def less = pairs.count { |pair| pair.change.negative? }
      def same = pairs.count { |pair| !pair.changed? }
      def fell_less = pairs.count(&:fell_less?)
      def fell_more = pairs.count(&:fell_more?)

      def costliest = pairs.select { |pair| pair.change.negative? }.min_by(&:change)
      def most_helpful = pairs.select { |pair| pair.change.positive? }.max_by(&:change)

      # Over the tests it changed; nil without any.
      def median_change_pct = Median.of(pairs.select(&:changed?).map(&:change_pct))
    end

    # Nil until enough tests are stored.
    def self.build(kind)
      tests = ExitLimitResult.recent.complete_tests(kind)
      new(kind: kind, tests: tests) if ExitLimitResult.enough?(tests)
    end

    attr_reader :kind

    def initialize(kind:, tests:)
      @kind = kind
      @tests = tests
    end

    # The same tests with a trailing stop, once enough of them are stored.
    def trailing
      @trailing ||= self.class.build(:trailing_stop)
    end

    def levels
      @levels ||= ExitLimitResult::LEVELS.fetch(kind).map do |level|
        Level.new(percent: level, pairs: @tests.keys.map { |key, symbol| pair(key, symbol, level) })
      end
    end

    def shown = levels.find { |level| level.percent == SHOWN.fetch(kind) }

    def symbols = Example::ASSETS.select { |symbol| @tests.keys.any? { |_, tested| tested == symbol } }
    def templates = RuleTemplate.all.select { |template| @tests.keys.any? { |key, _| key == template.key } }

    def pair(key, symbol, level = SHOWN.fetch(kind))
      results = @tests[[key, symbol]]
      results && Pair.new(limited: results.fetch([kind, level]), plain: results.fetch(nil))
    end

    def starts_on = @tests.values.map { |results| results.fetch(nil).starts_on }.min
    def data_through = @tests.values.map { |results| results.fetch(nil).data_through }.max

    def method_points
      ["same", "close", "wait", *(%w[trailing start] if trailing), "limits"]
    end

    # A strategy already filled in. A profit target needs one with a sell rule, or it would replace the exit.
    def form_params
      { template: kind == :take_profit ? "breakout" : "golden_cross", config: { kind => SHOWN.fetch(kind) } }
    end
  end
end
