# frozen_string_literal: true

module Performers
  class QuarterPage < PeriodPage
    attr_reader :quarter

    def self.build(quarter:)
      new(quarter: quarter)
    end

    # The running quarter, and the last one until its final session has arrived.
    def self.unfinished?(quarter)
      quarter.between?(Assets::PeriodPerformersService::FIRST_MONTH, Date.current) &&
        Assets::PeriodPerformersService.quarters.exclude?(quarter)
    end

    def initialize(quarter:)
      super()
      @quarter = quarter
      raise ActiveRecord::RecordNotFound unless quarters.include?(quarter) && result
    end

    private

    def dates = quarter.all_quarter
  end
end
