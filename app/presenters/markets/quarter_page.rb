# frozen_string_literal: true

module Markets
  class QuarterPage < PeriodPage
    attr_reader :quarter

    delegate :year, to: :quarter

    def self.build(quarter:)
      new(quarter: quarter)
    end

    def self.awaiting_first_session?(quarter)
      quarter.between?(Date.new(PeriodService::FIRST_YEAR), Date.current) && PeriodService.quarters.exclude?(quarter)
    end

    def initialize(quarter:)
      super()
      @quarter = quarter
      raise ActiveRecord::RecordNotFound if quarters.exclude?(quarter) || closes.empty?
    end

    def part = "q#{quarter.quarter}"
    def title_key = finished? ? "quarter_pages.markets.title" : "quarter_pages.markets.title_so_far"
    def description_key = "quarter_pages.markets.#{finished? ? 'seo_description' : 'seo_description_so_far'}"
    def ranked_stocks? = Assets::PeriodPerformersService.quarters.include?(quarter)

    private

    def period = quarter.all_quarter
  end
end
