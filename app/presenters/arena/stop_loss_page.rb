# frozen_string_literal: true

module Arena
  # Every stored test with a stop-loss next to the same test without one.
  class StopLossPage
    SHOWN = 10 # the stop-loss the headline and the grid are about, in percent
    ENOUGH = 0.75 # of today's tests: the first run takes minutes, and its first results prove nothing
    MAX_LAG = 14.days # behind the newest test, or the totals would mix different periods

    Pair = Data.define(:stopped, :plain) do
      def change = stopped.became - plain.became
      def changed? = !change.zero?
      def change_pct = change * 100.0 / plain.became
      def fell_less? = drop_change.positive?
      def fell_more? = drop_change.negative?

      private

      def drop_change = stopped.max_drawdown_pct.round(1) - plain.max_drawdown_pct.round(1)
    end

    Level = Data.define(:stop_loss, :pairs) do
      def total = pairs.size
      def more = pairs.count { |pair| pair.change.positive? }
      def less = pairs.count { |pair| pair.change.negative? }
      def same = pairs.count { |pair| !pair.changed? }
      def fell_less = pairs.count(&:fell_less?)
      def fell_more = pairs.count(&:fell_more?)

      # Over the tests it changed; nil without any.
      def median_change_pct
        changes = pairs.select(&:changed?).map(&:change_pct).sort
        middle = changes.size / 2
        return unless changes.any?

        changes.size.odd? ? changes[middle] : changes[(middle - 1)..middle].sum / 2
      end
    end

    # Nil until enough tests are stored.
    def self.build
      newest = StopLossResult.maximum(:data_through)
      return if newest.nil?

      expected = StopLossResult.examples.map { |example| example.key.values }
      tests = StopLossResult.where(data_through: (newest - MAX_LAG)..).complete_tests.slice(*expected)
      new(tests: tests) if tests.size >= expected.size * ENOUGH
    end

    def initialize(tests:)
      @tests = tests
    end

    def levels
      @levels ||= StopLossResult::LEVELS.map do |level|
        Level.new(stop_loss: level, pairs: @tests.keys.map { |key, symbol| pair(key, symbol, level) })
      end
    end

    def shown = levels.find { |level| level.stop_loss == SHOWN }

    def symbols = Example::ASSETS.select { |symbol| @tests.keys.any? { |_, tested| tested == symbol } }
    def templates = RuleTemplate.all.select { |template| @tests.keys.any? { |key, _| key == template.key } }

    def pair(key, symbol, level = SHOWN)
      results = @tests[[key, symbol]]
      results && Pair.new(stopped: results.fetch(level), plain: results.fetch(nil))
    end

    def starts_on = @tests.values.map { |results| results.fetch(nil).starts_on }.min
    def data_through = @tests.values.map { |results| results.fetch(nil).data_through }.max

    # The best-known strategy that a stop-loss can change, already filled in.
    def form_params = { template: "golden_cross", config: { stop_loss: SHOWN } }
  end
end
