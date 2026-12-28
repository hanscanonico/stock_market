# frozen_string_literal: true

module Quarters
  class IndexPage
    STUDY = "quarters"
    NUMBERS = 1..4
    RECENT_YEARS = 20

    Season = Data.define(:number, :quarters) do
      delegate :rise_share, :average, to: :summary

      def recent_average = ChangeSummary.of(quarters.last(RECENT_YEARS).map(&:change)).average

      def best = quarters.max_by(&:change)
      def worst = quarters.min_by(&:change)

      private

      def summary = ChangeSummary.of(quarters.map(&:change))
    end

    Year = Data.define(:number, :quarters, :change, :complete)

    Index = Data.define(:key, :name, :symbol, :since, :result) do
      delegate :last_date, to: :result

      def so_far(live) = LiveQuotes::PeriodSoFar.newest_of(latest, live)

      def complete = quarters.select(&:complete)
      def rise_share = ChangeSummary.of(complete.map(&:change)).rise_share
      def seasons = complete.group_by(&:number).sort.map { |number, all| Season.new(number: number, quarters: all) }
      def chart = Charts::Columns.new(seasons.to_h { [it.number, [it.average, it.recent_average]] })

      # Newest first, each with four quarters: nil where we have no change.
      def years
        by_year = quarters.group_by(&:year)
        result.years.slice(*by_year.keys).sort.reverse.map do |year, change|
          Year.new(number: year, quarters: by_year.fetch(year).index_by(&:number).values_at(*NUMBERS),
                   change: change, complete: year < last_date.year || fourth_complete?(by_year.fetch(year)))
        end
      end

      def unfinished? = !years.all?(&:complete)

      private

      # That of the last close.
      def latest
        last_day = last_date.end_of_quarter
        quarter = quarters.find { |candidate| candidate.last_day == last_day }
        return unless quarter

        PeriodUnderWay.new(first_day: last_day.beginning_of_quarter, last_day: last_day, change: quarter.change,
                           as_of: last_date)
      end

      def fourth_complete?(quarters) = quarters.any? { |quarter| quarter.number == 4 && quarter.complete }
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
