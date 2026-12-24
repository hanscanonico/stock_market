# frozen_string_literal: true

module StockMoves
  class YearPage
    # Companies bought or delisted before we listed our stocks are missing from older years.
    FIRST_YEAR = Assets::PeriodPerformersService::FIRST_MONTH.year

    attr_reader :year

    delegate :session_date, :compared, :falls, :rises, :large_falls, :large_rises, to: :result, allow_nil: true

    class << self
      def running = new(year: (Assets::UsSession.new.date || Date.current).year)

      def finished(year)
        raise ActiveRecord::RecordNotFound unless finished_years.include?(year)

        new(year: year)
      end

      def finished_years = Assets::PeriodPerformersService.years

      # The running year, and the last one until its final session has arrived.
      def unfinished?(year) = year.between?(FIRST_YEAR, Date.current.year) && finished_years.exclude?(year)
    end

    def initialize(year:)
      @year = year
    end

    def other_years = self.class.finished_years.reverse - [year]
    def min_percent = Assets::OneDayMovesService::MIN_PERCENT
    def large_percent = Assets::OneDayMovesService::LARGE_PERCENT
    def min_traded_millions = Assets::OneDayMovesService::MIN_TRADED / 1_000_000

    private

    def result
      @result ||= Assets::OneDayMovesService.call(dates: Date.new(year).all_year)
    end
  end
end
