# frozen_string_literal: true

module GroupReturns
  # A list of assets ranked by their return over a finished month. A page names its MEMBERS and its BENCHMARKS.
  class MonthPage
    # The list is today's: the further back, the more of its members would not have been on it yet.
    FIRST_MONTH = Date.new(2025, 1, 1)

    attr_reader :month

    class << self
      def build(month:) = new(month: month)
      def months = Assets::GroupSession.new(self::MEMBERS::SYMBOLS).finished_months(since: FIRST_MONTH)

      # The running month, and the last one until its final session has arrived.
      def unfinished?(month) = month.between?(FIRST_MONTH, Date.current) && months.exclude?(month)
    end

    delegate :first_date, :last_date, :session_date, :risen, :median, :performers, to: :result

    def initialize(month:)
      @month = month
      raise ActiveRecord::RecordNotFound unless months.include?(month) && result&.performers.present?
    end

    def months = @months ||= self.class.months
    def compared = performers.size
    def missing_count = self.class::MEMBERS::SYMBOLS.size - compared
    def checked_on = self.class::MEMBERS::CHECKED_ON
    def since? = session_date > last_date
    def label(performer) = performer.name

    private

    def result
      @result ||= Assets::GroupPerformersService.call(symbols: self.class::MEMBERS::SYMBOLS,
                                                      benchmarks: self.class::BENCHMARKS, dates: month.all_month)
    end
  end
end
