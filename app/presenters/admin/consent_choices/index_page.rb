# frozen_string_literal: true

module Admin
  module ConsentChoices
    class IndexPage
      DAILY_WINDOW = 30.days

      def self.build(...)
        new(...)
      end

      def overall
        @overall ||= ConsentTally.split
      end

      def daily
        @daily ||= ConsentTally.since(DAILY_WINDOW.ago.to_date).splits_by_day.sort.reverse
      end

      def daily_window_days = DAILY_WINDOW.in_days.to_i
    end
  end
end
