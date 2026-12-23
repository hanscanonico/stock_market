# frozen_string_literal: true

module Cac40Stocks
  class MonthPage
    # The list is today's members: the further back, the more of them were not in the index yet.
    FIRST_MONTH = Date.new(2025, 1, 1)
    INDEX = "^FCHI"
    # The index leaves dividends out; this fund, which tracks it, takes them in like the stocks.
    INDEX_FUND = HoldingPeriods::IndexPage::CAC40_FUND

    attr_reader :month

    def self.build(month:)
      new(month: month)
    end

    def self.months = Assets::GroupSession.new(Cac40::SYMBOLS).finished_months(since: FIRST_MONTH)

    # The running month, and the last one until its final session has arrived.
    def self.unfinished?(month) = month.between?(FIRST_MONTH, Date.current) && months.exclude?(month)

    delegate :first_date, :last_date, :session_date, :risen, :median, :performers, to: :result

    def initialize(month:)
      @month = month
      raise ActiveRecord::RecordNotFound unless months.include?(month) && result&.performers.present?
    end

    def months = @months ||= self.class.months
    def compared = performers.size
    def missing_count = Cac40::SYMBOLS.size - compared
    def checked_on = Cac40::CHECKED_ON
    def since? = session_date > last_date
    def index_change = result.benchmarks[INDEX]
    def index_change_with_dividends = result.benchmarks[INDEX_FUND]

    private

    def result
      @result ||= Assets::GroupPerformersService.call(symbols: Cac40::SYMBOLS, benchmarks: [INDEX, INDEX_FUND],
                                                      dates: month.all_month)
    end
  end
end
