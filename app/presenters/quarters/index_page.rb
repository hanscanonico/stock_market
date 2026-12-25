# frozen_string_literal: true

module Quarters
  class IndexPage
    STUDY = "quarters"
    NUMBERS = 1..4

    Season = Data.define(:number, :quarters) do
      delegate :rise_share, :average, to: :summary

      def best = quarters.max_by(&:change)
      def worst = quarters.min_by(&:change)

      private

      def summary = ChangeSummary.of(quarters.map(&:change))
    end

    Year = Data.define(:number, :quarters, :change, :complete)

    Index = Data.define(:key, :name, :symbol, :since, :result) do
      delegate :last_date, to: :result

      def latest = quarters.reject(&:complete).last

      def so_far(live)
        return unless latest

        LiveQuotes::PeriodSoFar.new(change: latest.change, as_of: last_date, last_day: latest.last_day, live: live)
      end

      def complete = quarters.select(&:complete)
      def rise_share = ChangeSummary.of(complete.map(&:change)).rise_share
      def seasons = complete.group_by(&:number).sort.map { |number, all| Season.new(number: number, quarters: all) }

      # Newest first, each with four quarters: nil where we have no change.
      def years
        by_year = quarters.group_by(&:year)
        result.years.slice(*by_year.keys).sort.reverse.map do |year, change|
          Year.new(number: year, quarters: by_year.fetch(year).index_by(&:number).values_at(*NUMBERS),
                   change: change, complete: year < last_date.year)
        end
      end

      private

      def quarters = result.quarters.select { |quarter| quarter.year >= since }
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40])
                   .select { |index| index.result && index.years.any? }
    end

    def last_date = indexes.map(&:last_date).max

    private

    def cac40 = index(:cac40, "CAC 40", "^FCHI", since: 1990)
    def sp500 = index(:sp500, "S&P 500", "^GSPC", since: 1950)

    def index(key, name, symbol, since:)
      result = Assets::QuartersService.call(symbol: symbol)
      Index.new(key: key, name: name, symbol: symbol, since: since, result: result)
    end
  end
end
