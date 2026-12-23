# frozen_string_literal: true

module Performers
  class MonthPage < PeriodPage
    attr_reader :month

    def self.build(month:)
      new(month: month)
    end

    # The running month, and the last one until its final session has arrived.
    def self.unfinished?(month)
      month.between?(Assets::PeriodPerformersService::FIRST_MONTH, Date.current) &&
        Assets::PeriodPerformersService.months.exclude?(month)
    end

    def initialize(month:)
      super()
      @month = month
      raise ActiveRecord::RecordNotFound unless months.include?(month) && result
    end

    def months = @months ||= Assets::PeriodPerformersService.months

    private

    def dates = month.all_month
  end
end
