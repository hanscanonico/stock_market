# frozen_string_literal: true

module Arena
  # What a ready-made strategy made on one asset with one of its numbers moved, or with none when +step+ is nil.
  class SettingResult < ApplicationRecord
    include StudyResult

    STEPS = [-20, -10, 10, 20].freeze # in percent

    def self.examples = super.select { |example| Setting.all_in(example.config).any? }

    def self.due_examples
      done = renewed.setting_tests.map { |test| test.example.key }
      examples.reject { |example| done.include?(example.key) }
    end

    # The tests that have all their results.
    def self.setting_tests
      stored = tests
      examples.filter_map { |example| SettingTest.build(example, stored[example.key.values]) }
    end

    def setting = step && Setting.new(indicator: indicator, field: field, value: value)
  end
end
