# frozen_string_literal: true

module Performers
  class YearPage < PeriodPage
    attr_reader :year

    def self.build(year:)
      new(year: year)
    end

    # The running year, and the last one until its final session has arrived.
    def self.unfinished?(year)
      year.between?(Assets::PeriodPerformersService::FIRST_MONTH.year, Date.current.year) &&
        Assets::PeriodPerformersService.years.exclude?(year)
    end

    def initialize(year:)
      super()
      @year = year
      raise ActiveRecord::RecordNotFound unless Assets::PeriodPerformersService.years.include?(year) && result
    end

    def months = Assets::PeriodPerformersService.months.select { |month| month.year == year }

    private

    def dates = Date.new(year).all_year
  end
end
