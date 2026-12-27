# frozen_string_literal: true

module Assets
  # For a session with a `date`: which calendar months it has completed.
  module SessionMonths
    # Most closes arrive hours after the first ones.
    def last_finished_month
      return unless date

      month = date.beginning_of_month
      ExchangeSession.last_close?(date, date.end_of_month) ? month : month.prev_month
    end

    # Both exchanges, New York and Paris, open on every year's last weekday.
    def last_finished_year
      last_finished_month&.then { |month| month.next_month.year - 1 }
    end

    # `since` is the first day of a month, or of a quarter for the quarters.
    def finished_months(since:) = months_until(last_finished_month, since: since)

    # The finished months, and the one under way once it has had a session.
    def begun_months(since:) = months_until(date, since: since)

    # Each quarter is named by its first day, like a month.
    def finished_quarters(since:)
      finished_months(since: since).select { |month| (month.month % 3).zero? }.map(&:beginning_of_quarter)
    end

    def begun_quarters(since:) = begun_months(since: since).map(&:beginning_of_quarter).uniq

    private

    def months_until(day, since:) = day ? (since..day).step(1.month).to_a : []
  end
end
