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

    # Over once its numbers are, which wait for every market they rank, not only for most US stocks.
    def title_key
      if numbers ? numbers.finished? : finished?
        "markets.title"
      else
        "markets.title_so_far"
      end
    end

    def other_years = years.reverse - [year]

    def numbers
      return @numbers if defined?(@numbers)

      @numbers = YearNumbers.build(year: year, groups: groups, finished: finished?, live: now.present?)
    end

    private

    def period = Date.new(year).all_year

    def years = @years ||= PeriodService.years
  end
end
