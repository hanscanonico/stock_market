# frozen_string_literal: true

module Performers
  class IndexPage
    def self.build
      new
    end

    delegate :session_date, to: :result

    def finished_years = Assets::PeriodPerformersService.years.reverse
    def months = @months ||= Assets::PeriodPerformersService.months
    def quarters = @quarters ||= Assets::PeriodPerformersService.quarters
    def periods = result.periods.reject { |period| period.compared.zero? }
    def year = (session_date || Date.current).year

    private

    def result
      @result ||= Assets::PerformersService.call
    end
  end
end
