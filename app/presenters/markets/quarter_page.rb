# frozen_string_literal: true

module Markets
  class QuarterPage < PeriodPage
    attr_reader :quarter

    delegate :year, to: :quarter

    def self.build(quarter:)
      new(quarter: quarter)
    end

    # The running quarter, and the last one until its final session has arrived.
    def self.unfinished?(quarter)
      quarter.between?(Date.new(PeriodService::FIRST_YEAR), Date.current) && PeriodService.quarters.exclude?(quarter)
    end

    def initialize(quarter:)
      super()
      @quarter = quarter
      raise ActiveRecord::RecordNotFound if quarters.exclude?(quarter) || groups.empty?
    end

    def ranked_stocks? = Assets::PeriodPerformersService.quarters.include?(quarter)

    private

    def period = quarter.all_quarter
  end
end
