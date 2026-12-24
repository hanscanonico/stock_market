# frozen_string_literal: true

module Arena
  # What a study made of an example on a single asset, whose replays take seconds.
  module StudyResult
    extend ActiveSupport::Concern
    include WeeklyResult

    PLENTY = 50 # tests, whatever the share: new assets must not hide a study until the next run

    class_methods do
      def examples = Example.all.select(&:symbol)

      # { [key, symbol] => results }, for today's examples.
      def tests
        all.group_by { |result| [result.example_key, result.example_symbol] }
           .slice(*examples.map { |example| example.key.values })
      end

      def enough?(tests) = tests.any? && tests.size >= [examples.size * WeeklyResult::ENOUGH_SHARE, PLENTY].min

      # In the order of the ready-made strategies.
      def file_rows = recent.order(:id).tests.values.flatten
    end
  end
end
