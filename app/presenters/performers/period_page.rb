# frozen_string_literal: true

module Performers
  # What the pages of a finished month and of a finished year share.
  class PeriodPage
    delegate :first_date, :last_date, :session_date, :compared, :risen, :median, :benchmark, :best, :worst, to: :result

    def since? = session_date > last_date

    private

    def result
      @result ||= Assets::PeriodPerformersService.call(dates: dates)
    end
  end
end
