# frozen_string_literal: true

module Comparisons
  # Two assets' figures over the same days: every start and end is a session they share.
  class FiguresService
    include Callable

    CHART_YEARS = 5
    LONGEST_BREAK_DAYS = 10

    Bar = Data.define(:date, :close)
    Side = Data.define(:asset, :close, :first_date, :last_date, :year_range)
    # +gap+ says why both changes are nil: :start, :end, or the range of days without a shared session.
    Window = Data.define(:label, :changes, :gap)
    Result = Data.define(:end_date, :stale, :later_start, :sides, :windows, :year_range_gaps, :chart_data) do
      def gaps = windows.filter_map(&:gap).uniq
    end

    def initialize(assets:, today: Date.current)
      @assets = assets
      @today = today
    end

    def call
      return if shared_dates.empty?

      Result.new(end_date: end_date, stale: stale?, later_start: sides.max_by(&:first_date), sides: sides,
                 windows: windows, year_range_gaps: year_range_gaps, chart_data: chart_data)
    end

    private

    def histories
      @histories ||= @assets.map { |asset| asset.asset_values.order(:date).pluck(:date, :close).to_h }
    end

    def shared_dates
      @shared_dates ||= histories.map(&:keys).reduce(:&)
    end

    def end_date = shared_dates.last

    def stale? = end_date < @today - Asset::STALE_AFTER_DAYS

    # Like the instrument page, periods count back from today, unless the shared session is too old for that.
    def anchor_base = stale? ? end_date : @today

    def sides
      @sides ||= @assets.zip(histories).map do |asset, history|
        Side.new(asset: asset, close: history[end_date], first_date: history.keys.first, last_date: history.keys.last,
                 year_range: year_range(history))
      end
    end

    def windows
      Assets::ReturnsStripService::WINDOWS.map do |window|
        anchor = window[:anchor].call(anchor_base)
        gap = gap(anchor)
        Window.new(label: window[:label], changes: gap ? [nil, nil] : changes_since(anchor), gap: gap)
      end
    end

    def changes_since(anchor)
      start = shared_dates[next_index(anchor) - 1]
      histories.map { |history| ((history[end_date] - history[start]) / history[start].to_f) * 100 }
    end

    def gap(anchor)
      return :end if anchor >= end_date
      return :start if next_index(anchor).zero?

      before, after = shared_dates[next_index(anchor) - 1, 2]
      (before..after) if before < anchor && after - before > LONGEST_BREAK_DAYS
    end

    def next_index(anchor) = shared_dates.bsearch_index { |date| date > anchor }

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

    def chart_data
      start = end_date.prev_year(CHART_YEARS)
      dates = shared_dates.select { |date| date >= start }
      bars = histories.map { |history| dates.map { |date| Bar.new(date, history[date]) } }
      Charts::DataBuilderService.call(asset: @assets.first, asset_values: bars.first,
                                      comparison_asset: @assets.last, comparison_asset_values: bars.last)
    end
  end
end
