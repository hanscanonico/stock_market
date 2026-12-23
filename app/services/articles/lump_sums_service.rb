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
    Result = Data.define(:series, :first_start, :last_start, :overall, :decades, :median_lead)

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
                 overall: score(leads.values), decades: decades(leads), median_lead: median(leads.values))
    end

    # The first month is left out when the history starts after its first days.
    def month_starts(bars)
      starts = bars.uniq { |date, _| date.beginning_of_month }
      starts.first && starts.first.first.day > START_TOLERANCE_DAYS ? starts.drop(1) : starts
    end

    # In percent of the sum, once the last part has been invested for a month.
    def leads(starts)
      starts.each_cons(PARTS + 1).to_h do |window|
        *bought, (_, value) = window
        shares = bought.map { |_, close| 1 / close }
        [window.first.first, (value * (shares.first - (shares.sum / PARTS)) * 100).round(9)]
      end
    end

    def score(leads) = Score.new(ahead: leads.count(&:positive?), total: leads.size)

    def decades(leads)
      leads.group_by { |date, _| date.year / 10 * 10 }.transform_values { |pairs| score(pairs.map(&:last)) }
    end

    def median(values)
      sorted = values.sort
      middle = sorted.size / 2
      sorted.size.odd? ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2
    end
  end
end
