# frozen_string_literal: true

module Arena
  # Every number of the ready-made strategies, moved a little, over all the assets they are tested on.
  class IndicatorSettingsPage
    ENOUGH = 0.75 # of today's tests: the first run takes minutes, and its first results prove nothing

    # One number of one strategy, over the assets.
    Row = Data.define(:template, :setting, :tests) do
      def total = tests.size * SettingResult::STEPS.size
      def better = SettingResult::STEPS.sum { |step| tests.count { |test| test.change(setting, step).positive? } }

      def median_change_pct(step)
        changes = tests.map { |test| test.change_pct(setting, step) }.sort
        middle = changes.size / 2
        changes.size.odd? ? changes[middle] : changes[(middle - 1)..middle].sum / 2
      end
    end

    # Nil until enough tests are stored.
    def self.build
      tests = SettingResult.recent.setting_tests
      new(tests: tests) if tests.any? && tests.size >= SettingResult.examples.size * ENOUGH
    end

    def initialize(tests:)
      @tests = tests
    end

    def rows
      @tests.group_by { |test| test.example.template }.flat_map do |template, tests|
        tests.first.settings.map { |setting| Row.new(template: template, setting: setting, tests: tests) }
      end
    end

    def total = @tests.sum(&:total)
    def better = @tests.sum(&:better)
    def worse = @tests.sum(&:worse)
    def same = total - better - worse

    # The test whose result depends the most on its numbers.
    def widest = @tests.max_by(&:spread)

    def strategies_count = @tests.map { |test| test.example.template.key }.uniq.size
    def assets_count = @tests.map { |test| test.example.symbol }.uniq.size
    def starts_on = @tests.map { |test| test.usual.starts_on }.min
    def data_through = @tests.map { |test| test.usual.data_through }.max

    # The strategy whose numbers matter the most, already filled in.
    def form_params = { template: widest.example.template.key }
  end
end
