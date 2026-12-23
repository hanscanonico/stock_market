# frozen_string_literal: true

module Markets
  class MonthPage < PeriodPage
    attr_reader :month

    def self.build(month:)
      new(month: month)
    end

    # The running month, and the last one until its final session has arrived.
    def self.unfinished?(month)
      month.between?(Date.new(PeriodService::FIRST_YEAR), Date.current) && PeriodService.months.exclude?(month)
    end

    def initialize(month:)
      super()
      @month = month
      raise ActiveRecord::RecordNotFound if months.exclude?(month) || groups.empty?
    end

    def months = @months ||= PeriodService.months.select { |other| other.year == month.year }

    def ranked_stocks? = Assets::PeriodPerformersService.months.include?(month)

    private

    def period = month.all_month
  end
end
