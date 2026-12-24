# frozen_string_literal: true

module Markets
  class MonthPage < PeriodPage
    attr_reader :month

    delegate :year, to: :month

    def self.build(month:)
      new(month: month)
    end

    def self.awaiting_first_session?(month)
      month.between?(Date.new(PeriodService::FIRST_YEAR), Date.current) && PeriodService.months.exclude?(month)
    end

    def initialize(month:)
      super()
      @month = month
      raise ActiveRecord::RecordNotFound if months.exclude?(month) || closes.empty?
    end

    def part = month.strftime("%m")
    def title_key = finished? ? "markets.title" : "markets.month_so_far"
    def description_key = finished? ? "markets.seo.month_description" : "markets.seo.month_so_far_description"
    def ranked_stocks? = Assets::PeriodPerformersService.months.include?(month)

    private

    def period = month.all_month
  end
end
