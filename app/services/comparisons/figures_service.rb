# frozen_string_literal: true

module Comparisons
  # Two assets' figures over the same days: every start and end is a session they share.
  class FiguresService
    include Callable

    CHART_YEARS = 5

    Bar = Data.define(:date, :close)
    Side = Data.define(:asset, :close, :first_date, :last_date, :year_range)
    Result = Data.define(:end_date, :stale, :later_start, :sides, :windows, :year_range_gaps, :chart_data) do
      def gaps = windows.filter_map(&:gap).uniq
    end

    def initialize(assets:, today: Date.current)
      @assets = assets
      @sessions = SharedSessions.new(assets, today: today)
    end

    def call
      return if end_date.nil?

      Result.new(end_date: end_date, stale: @sessions.stale?, later_start: sides.max_by(&:first_date), sides: sides,
                 windows: @sessions.windows, year_range_gaps: year_range_gaps, chart_data: chart_data)
    end

    private

    def end_date = @sessions.end_date

    def sides
      @sides ||= @assets.zip(@sessions.histories).map do |asset, history|
        first_date, last_date = span(asset)
        Side.new(asset: asset, close: history[end_date], first_date: first_date, last_date: last_date,
                 year_range: year_range(history))
      end
    end

    def span(asset)
      date = Assets::Value.arel_table[:date]
      asset.asset_values.pick(date.minimum, date.maximum)
    end

    # Same rule as Assets::YearRange, ending at the shared session instead of each asset's own last bar.
    def year_range(history)
      year = history.select { |date, _close| date.between?(end_date - Assets::YearRange::LOOKBACK_DAYS, end_date) }
      closes = year.values
      return :short if year.keys.first > end_date - Assets::YearRange::MIN_HISTORY_DAYS
      return :low if closes.min < Assets::YearRange::MIN_CLOSE

      Assets::YearRange.new(low: closes.min, high: closes.max, close: closes.last)
    end

    def year_range_gaps
      sides.select { |side| side.year_range.is_a?(Symbol) }
    end

    # The day that the table counts five years from, for the same change at the end of each line.
    def chart_start
      @chart_start ||= @sessions.windows.find { |window| window.label == "#{CHART_YEARS}Y" }.from ||
                       end_date.prev_year(CHART_YEARS)
    end

    def chart_data
      dates = @sessions.dates.select { |date| date >= chart_start }
      bars = @sessions.histories.map { |history| dates.map { |date| Bar.new(date, history[date]) } }
      Charts::DataBuilderService.call(asset: @assets.first, asset_values: bars.first,
                                      comparison_asset: @assets.last, comparison_asset_values: bars.last)
    end
  end
end
