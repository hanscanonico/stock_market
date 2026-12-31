# frozen_string_literal: true

module Markets
  class YearPage < PeriodPage
    attr_reader :year

    def self.build(year:)
      new(year: year)
    end

    def self.latest_year
      PeriodService.years.last or raise ActiveRecord::RecordNotFound
    end

    def self.awaiting_first_session?(year)
      year.between?(PeriodService::FIRST_YEAR, Date.current.year) && PeriodService.years.exclude?(year)
    end

    def initialize(year:)
      super()
      @year = year
      raise ActiveRecord::RecordNotFound if years.exclude?(year) || closes.empty?
    end

    def title_key = finished? ? "markets.title" : "markets.title_so_far"

    def other_years = years.reverse - [year]

    # On the closes, not the current prices: the figures it sets beside them have none.
    def numbers
      return @numbers if defined?(@numbers)

      @numbers = YearNumbers.build(year: year, closes: closes, finished: finished?)
    end

    private

    def period = Date.new(year).all_year

    def years = @years ||= PeriodService.years
  end
end
