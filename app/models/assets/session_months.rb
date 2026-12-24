# frozen_string_literal: true

module Assets
  # For a session with a `date`: which calendar months it has completed.
  module SessionMonths
    # Most closes arrive hours after the first ones. When a month's last weekday is a holiday, the next session ends it.
    def last_finished_month
      return unless date

      next_month = date.next_month.beginning_of_month
      date >= next_month.prev_weekday ? date.beginning_of_month : date.prev_month.beginning_of_month
    end

    # Both exchanges, New York and Paris, open on every year's last weekday.
    def last_finished_year
      last_finished_month&.then { |month| month.next_month.year - 1 }
    end

    def finished_months(since:)
      last_month = last_finished_month
      last_month ? (since..last_month).select { |day| day.day == 1 } : []
    end

    # The finished months, and the one under way once it has had a session.
    def begun_months(since:) = date ? (since..date).select { |day| day.day == 1 } : []

    # Each quarter is named by its first day, like a month. `since` is the first day of a quarter.
    def finished_quarters(since:)
      finished_months(since: since).select { |month| (month.month % 3).zero? }.map(&:beginning_of_quarter)
    end

    def begun_quarters(since:) = begun_months(since: since).map(&:beginning_of_quarter).uniq
  end
end
