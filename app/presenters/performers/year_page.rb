# frozen_string_literal: true

module Performers
  class YearPage
    attr_reader :year

    def self.build(year:)
      new(year: year)
    end

    # The running year, and the last one until its final session has arrived.
    def self.unfinished?(year)
      year.between?(Assets::YearPerformersService::FIRST_YEAR, Date.current.year) &&
        Assets::YearPerformersService.years.exclude?(year)
    end

    delegate :first_date, :last_date, :session_date, :compared, :risen, :median, :benchmark, :best, :worst, to: :result

    def initialize(year:)
      @year = year
      raise ActiveRecord::RecordNotFound unless Assets::YearPerformersService.years.include?(year) && result
    end

    def since? = session_date > last_date

    private

    def result
      @result ||= Assets::YearPerformersService.call(year: year)
    end
  end
end
