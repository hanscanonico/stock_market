# frozen_string_literal: true

module Extremes
  class IndexPage
    include BothIndexes

    STUDY = "extremes"

    # The day it went from 90 stocks to 500.
    SP500_FROM = Date.new(1957, 3, 4)

    Index = Data.define(:name, :symbol, :result) do
      delegate :first_date, :last_date, :periods, :rebounds, to: :result

      def worst_day = result.past_year.worst.first
      def best_day = result.past_year.best.first
      def days_of(year) = result.years[year]

      # { 1987 => [worst day, best day] }, nil for a year without a fall or without a rise.
      def yearly_days = result.years.transform_values { |days| [days.worst.first, days.best.first] }
      def chart = Charts::Ranges.new(yearly_days.transform_values { |days| days.map { |day| day ? day.change : 0 } })

      # The place that the day in progress takes in the list of days if it ends at its current price.
      def rank_now(live) = periods[:day].rank_of(live.change_in_progress)
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    def last_date = indexes.map(&:last_date).max
    def record_days = RecordDays.all

    private

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC", from: SP500_FROM)

    def index(name, symbol, from: nil)
      Index.new(name: name, symbol: symbol, result: Assets::ExtremesService.call(symbol: symbol, from: from))
    end
  end
end
