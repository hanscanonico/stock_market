# frozen_string_literal: true

module Articles
  # What each fund did between the high and the low of an index's own large falls.
  class FundFallsService
    include Callable
    include ArticleDataQueries

    Line = Data.define(:series, :changes)
    Result = Data.define(:as_of, :threshold, :falls, :index, :funds)

    def initialize(index:, funds:, since:, threshold: 15)
      @index = index
      @funds = funds
      @since = since
      @threshold = threshold
    end

    def call
      index = find_assets([@index]).first
      funds = find_assets(@funds)
      return if index.nil? || funds.empty?

      cached("fund_falls", [index, *funds], @index, @funds, @since, @threshold) { compute(funds) }
    end

    private

    def compute(funds)
      drawdowns = DrawdownsService.call(symbol: @index, since: @since, threshold: @threshold)
      return if drawdowns.nil?

      falls = drawdowns.episodes
      Result.new(as_of: drawdowns.as_of, threshold: @threshold,
                 falls: falls.map { |fall| fall.peak_date..fall.trough_date },
                 index: Line.new(series: drawdowns.series, changes: falls.map(&:depth)),
                 funds: funds.map { |fund| Line.new(series: series_for(fund), changes: changes(fund, falls)) })
    end

    # Only closes of the two days themselves: a nearby one would measure another fall.
    def changes(fund, falls)
      closes = fund.asset_values.where(date: falls.flat_map { |fall| [fall.peak_date, fall.trough_date] })
                   .pluck(:date, :close).to_h { |date, close| [date, close.to_f] }
      falls.map do |fall|
        before, after = closes.values_at(fall.peak_date, fall.trough_date)
        change_percent(before, after) if before && after
      end
    end
  end
end
