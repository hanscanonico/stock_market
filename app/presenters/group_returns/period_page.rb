# frozen_string_literal: true

module GroupReturns
  # A list of assets ranked by their return over a finished month, quarter or year.
  # A page names its `members` and `benchmarks`.
  class PeriodPage
    # The list is today's: the further back, the more of its members would not have been on it yet.
    FIRST_MONTH = Date.new(2025, 1, 1)

    attr_reader :dates

    class << self
      def for_month(month) = new(dates: month.all_month, finished: months.include?(month))
      def for_quarter(quarter) = new(dates: quarter.all_quarter, finished: quarters.include?(quarter))
      def for_year(year) = new(dates: Date.new(year).all_year, finished: years.include?(year))
      def months = session.finished_months(since: FIRST_MONTH)
      def quarters = session.finished_quarters(since: FIRST_MONTH)
      def years = (FIRST_MONTH.year..session.last_finished_year.to_i).to_a

      # The running month, quarter or year, and the last one until its final session has arrived.
      def unfinished_month?(month) = begun?(month) && months.exclude?(month)
      def unfinished_quarter?(quarter) = begun?(quarter) && quarters.exclude?(quarter)
      def unfinished_year?(year) = begun?(Date.new(year)) && years.exclude?(year)

      private

      def begun?(first_day) = first_day.between?(FIRST_MONTH, Date.current)
      def session = Assets::GroupSession.new(members::SYMBOLS)
    end

    delegate :members, :benchmarks, to: :class
    delegate :year, to: :first_day
    delegate :first_date, :last_date, :session_date, :risen, :median, :performers, to: :result

    def initialize(dates:, finished:)
      @dates = dates
      raise ActiveRecord::RecordNotFound unless finished && result&.performers.present?
    end

    def first_day = dates.begin
    def months = @months ||= self.class.months
    def quarters = @quarters ||= self.class.quarters
    def years = @years ||= self.class.years
    def compared = performers.size
    def missing_count = members::SYMBOLS.size - compared
    def checked_on = members::CHECKED_ON
    def since? = session_date > last_date
    def label(performer) = performer.name

    private

    def result
      @result ||= Assets::GroupPerformersService.call(symbols: members::SYMBOLS, benchmarks: benchmarks, dates: dates)
    end
  end
end
