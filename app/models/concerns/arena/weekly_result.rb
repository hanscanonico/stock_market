# frozen_string_literal: true

module Arena
  # What one replay of a study left, renewed once a week.
  module WeeklyResult
    extend ActiveSupport::Concern

    RENEW_AFTER = 6.days # the planning job runs daily, so each test is renewed once a week
    ENOUGH_SHARE = 0.75 # of today's tests: the first run takes minutes, and its first results prove nothing
    MAX_LAG = 14.days # behind the newest test, or the totals would mix different periods

    class_methods do
      def recent
        newest = maximum(:data_through)
        newest ? where(data_through: (newest - MAX_LAG)..) : none
      end

      # The newest test's: during the weekly renewal, the others may cover days a week older.
      def period = order(data_through: :desc).pick(:starts_on, :data_through)

      def renewed = where(created_at: RENEW_AFTER.ago..)

      def file_columns = self::FILE_COLUMNS
    end

    # Compared to the dollar, as shown.
    def became = final_value.round
  end
end
