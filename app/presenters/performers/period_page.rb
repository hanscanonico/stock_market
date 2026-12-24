# frozen_string_literal: true

module Performers
  # The US stocks that rose and fell the most over a finished month, quarter or year.
  class PeriodPage
    RANKING = Assets::PeriodPerformersService
    private_constant :RANKING

    class << self
      def for_month(month) = new(dates: month.all_month, finished: RANKING.months.include?(month))
      def for_quarter(quarter) = new(dates: quarter.all_quarter, finished: RANKING.quarters.include?(quarter))
      def for_year(year) = new(dates: Date.new(year).all_year, finished: RANKING.years.include?(year))

      # The running month, quarter or year, and the last one until its final session has arrived.
      def unfinished_month?(month) = begun?(month) && RANKING.months.exclude?(month)
      def unfinished_quarter?(quarter) = begun?(quarter) && RANKING.quarters.exclude?(quarter)
      def unfinished_year?(year) = begun?(Date.new(year)) && RANKING.years.exclude?(year)

      private

      def begun?(first_day) = first_day.between?(RANKING::FIRST_MONTH, Date.current)
    end

    delegate :year, to: :first_day
    delegate :first_date, :last_date, :session_date, :compared, :risen, :median, :benchmark, :best, :worst, to: :result

    def initialize(dates:, finished:)
      @dates = dates
      raise ActiveRecord::RecordNotFound unless finished && result
    end

    def first_day = @dates.begin
    def months = @months ||= RANKING.months
    def months_of_the_year = months.select { |month| month.year == year }
    def quarters = @quarters ||= RANKING.quarters
    def since? = session_date > last_date

    private

    def result
      @result ||= RANKING.call(dates: @dates)
    end
  end
end
