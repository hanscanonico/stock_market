# frozen_string_literal: true

module Arena
  # An example or a user's own test with its usual numbers, next to the same test with one of them moved.
  class SettingTest
    attr_reader :example, :usual, :settings

    # Nil unless +results+ hold each number of the example's rules at each step. Without an amount, one wasn't tried.
    def self.build(example, results)
      usual, moved = Array(results).partition { |result| result.step.nil? }
      moved = moved.index_by { |result| [result.setting, result.step] }
      needed = Setting.versions_in(example.config)
      return unless usual.one? && needed.all? { |key| moved.key?(key) }

      tried = moved.slice(*needed).select { |_version, result| result.became }
      new(example: example, usual: usual.first, moved: tried, settings: needed.map(&:first).uniq) if tried.any?
    end

    def self.of(example)
      build(example, SettingResult.recent.where(example.key))
    end

    def initialize(example:, usual:, moved:, settings:)
      @example = example
      @usual = usual
      @moved = moved
      @settings = settings
    end

    def total = @moved.size
    def better = changes.count(&:positive?)
    def worse = changes.count(&:negative?)
    # Among the runs with a number moved.
    def lowest = @moved.values.map(&:became).min
    def highest = @moved.values.map(&:became).max
    def spread = highest.fdiv([lowest, 1].max)

    def tried?(setting, step) = @moved.key?([setting, step])
    def untried_steps? = total < settings.size * SettingResult::STEPS.size
    def of_rotation? = settings.all?(&:of_rotation?)
    def became(setting, step) = @moved.fetch([setting, step]).became
    def change(setting, step) = became(setting, step) - usual.became
    def change_pct(setting, step) = change(setting, step) * 100.0 / usual.became

    private

    def changes = @moved.keys.map { |setting, step| change(setting, step) }
  end
end
