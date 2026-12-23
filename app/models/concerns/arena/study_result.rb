# frozen_string_literal: true

module Arena
  # What a study made of an example on a single asset, whose replays take seconds.
  module StudyResult
    extend ActiveSupport::Concern

    RENEW_AFTER = 6.days # the planning job runs daily, so each test is renewed once a week
    ENOUGH_SHARE = 0.75 # of today's tests: the first run takes minutes, and its first results prove nothing
    PLENTY = 50 # tests, whatever the share: new assets must not hide a study until the next run
    MAX_LAG = 14.days # behind the newest test, or the totals would mix different periods

    class_methods do
      def examples = Example.all.select(&:symbol)

      # { [key, symbol] => results }, for today's examples.
      def tests
        all.group_by { |result| [result.example_key, result.example_symbol] }
           .slice(*examples.map { |example| example.key.values })
      end

      def recent
        newest = maximum(:data_through)
        newest ? where(data_through: (newest - MAX_LAG)..) : none
      end

      def enough?(tests) = tests.any? && tests.size >= [examples.size * ENOUGH_SHARE, PLENTY].min

      # In the order of the ready-made strategies.
      def file_rows = recent.order(:id).tests.values.flatten
      def file_columns = self::FILE_COLUMNS

      def renewed = where(created_at: RENEW_AFTER.ago..)
    end

    # Compared to the dollar, as shown.
    def became = final_value.round
  end
end
