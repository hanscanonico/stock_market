# frozen_string_literal: true

module Articles
  # A sum invested at once against the same sum in 12 monthly parts, from every starting month.
  class LumpSumsService
    include Callable
    include ArticleDataQueries

    PARTS = 12

    Score = Data.define(:ahead, :total) do
      def share = 100.0 * ahead / total
    end
    # The average lead of the 12 starts of a year.
    Year = Data.define(:year, :change, :ytd)
    Result = Data.define(:series, :first_start, :last_start, :overall, :decades, :median_lead, :years) do
      def chart = (Charts::Columns.new(years.to_h { [it.year, [it.change]] }) if years.any?)
    end

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("lump_sums", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      leads = leads(month_starts(closes_since_last_hole(asset)))
      return if leads.empty?

      Result.new(series: series_for(asset), first_start: leads.keys.first, last_start: leads.keys.last,
                 overall: score(leads.values), decades: decades(leads), median_lead: Median.of(leads.values),
                 years: years(leads))
    end

    # In percent of the sum, once the last part has been invested for a month.
    def leads(starts)
      starts.each_cons(PARTS + 1).to_h do |window|
        *bought, (_, value) = window
        shares = bought.map { |_, close| 1 / close }
        [window.first.first, (value * (shares.first - (shares.sum / PARTS)) * 100).round(9)]
      end
    end

    def years(leads)
      leads.group_by { |date, _| date.year }.select { |_, starts| starts.size == 12 }
           .map { |year, starts| Year.new(year: year, change: starts.sum(&:last) / starts.size, ytd: false) }
    end

    def score(leads) = Score.new(ahead: leads.count(&:positive?), total: leads.size)

    def decades(leads)
      leads.group_by { |date, _| date.year / 10 * 10 }.transform_values { |pairs| score(pairs.map(&:last)) }
    end
  end
end
