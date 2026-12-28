# frozen_string_literal: true

module Arena
  # Every number of the ready-made strategies, moved a little, over all the assets they are tested on.
  class IndicatorSettingsPage
    # One number of one strategy, over the assets.
    Row = Data.define(:template, :setting, :tests) do
      # The rules are the same on every asset, so what one test tried they all did.
      def tried?(step) = tests.first.tried?(setting, step)
      def steps = SettingResult::STEPS.select { |step| tried?(step) }
      def total = tests.size * steps.size
      def better = steps.sum { |step| tests.count { |test| test.change(setting, step).positive? } }

      def median_change_pct(step) = Median.of(tests.map { |test| test.change_pct(setting, step) })
    end

    # Nil until enough tests are stored.
    def self.build
      tests = SettingResult.recent.setting_tests
      new(tests: tests) if SettingResult.enough?(tests)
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
