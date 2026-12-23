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
    Window = Data.define(:label, :year, :changes, :gap)
    Result = Data.define(:end_date, :stale, :later_start, :sides, :windows, :year_range_gaps, :chart_data) do
      def gaps = windows.filter_map(&:gap).uniq
    end

    def initialize(assets:, today: Date.current)
      @assets = assets
      @today = today
    end

    def call
      return if end_date.nil?

      Result.new(end_date: end_date, stale: stale?, later_start: sides.max_by(&:first_date), sides: sides,
                 windows: windows, year_range_gaps: year_range_gaps, chart_data: chart_data)
    end

    private

    def histories
      @histories ||= begin
        dates = history_start..end_date
        @assets.map { |asset| asset.asset_values.where(date: dates).order(:date).pluck(:date, :close).to_h }
      end
    end

    # The oldest window starts at the last shared session at or before its anchor, which a hole can put years earlier.
    # Without such a session, no shared one is older than the chart's start.
    def history_start
      oldest_anchor = Assets::ReturnsStripService::WINDOWS.map { |window| window[:anchor].call(anchor_base) }.min
      [last_shared_date(on_or_before: oldest_anchor), chart_start].compact.min
    end

    def last_shared_date(on_or_before: nil)
      first, second = @assets
      scope = first.asset_values.joins("JOIN asset_values partner ON partner.date = asset_values.date")
                   .where(partner: { asset_id: second.id })
      scope = scope.where(date: ..on_or_before) if on_or_before
      scope.order(date: :desc).pick(:date)
    end

    def shared_dates
      @shared_dates ||= histories.map(&:keys).reduce(:&)
    end

    def end_date
      return @end_date if defined?(@end_date)

      @end_date = last_shared_date
    end

    def stale? = end_date < @today - Asset::STALE_AFTER_DAYS

    # Like the instrument page, periods count back from today, unless the shared session is too old for that.
    def anchor_base = stale? ? end_date : @today

    def sides
      @sides ||= @assets.zip(histories).map do |asset, history|
        first_date, last_date = span(asset)
        Side.new(asset: asset, close: history[end_date], first_date: first_date, last_date: last_date,
                 year_range: year_range(history))
      end
    end

    def span(asset)
      date = Assets::Value.arel_table[:date]
      asset.asset_values.pick(date.minimum, date.maximum)
    end

    def windows
      Assets::ReturnsStripService::WINDOWS.map do |window|
        anchor = Assets::ReturnsStripService.start_of(window, today: anchor_base, session: end_date)
        gap = gap(anchor)
        year = Assets::ReturnsStripService.finished_year(window, today: @today, session: end_date)
        Window.new(label: window[:label], year: year, changes: gap ? [nil, nil] : changes_since(anchor), gap: gap)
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

    def chart_start = end_date.prev_year(CHART_YEARS)

    def chart_data
      dates = shared_dates.select { |date| date >= chart_start }
      bars = histories.map { |history| dates.map { |date| Bar.new(date, history[date]) } }
      Charts::DataBuilderService.call(asset: @assets.first, asset_values: bars.first,
                                      comparison_asset: @assets.last, comparison_asset_values: bars.last)
    end
  end
end
