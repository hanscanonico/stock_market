# frozen_string_literal: true

module Comparisons
  # Two assets' figures over the same days: both end at the newest session they share.
  class FiguresService
    include Callable

    CHART_YEARS = 5

    Bar = Data.define(:date, :close)
    Side = Data.define(:asset, :close, :first_date, :last_date, :year_range)
    # +gap+ says why both changes are nil: :start (one history begins after the anchor) or :end.
    Window = Data.define(:label, :changes, :gap)
    Result = Data.define(:end_date, :stale, :later_start, :sides, :windows, :year_range_gap, :chart_data) do
      def gaps = windows.filter_map(&:gap).uniq
    end

    def initialize(assets:, today: Date.current)
      @assets = assets
      @today = today
    end

    def call
      return if histories.any?(&:empty?) || shared.any?(&:empty?)

      Result.new(end_date: end_date, stale: stale?, later_start: sides.max_by(&:first_date), sides: sides,
                 windows: windows, year_range_gap: year_range_gap, chart_data: chart_data)
    end

    private

    def histories
      @histories ||= @assets.map { |asset| asset.asset_values.order(:date).pluck(:date, :close) }
    end

    def end_date
      @end_date ||= histories.map { |history| history.last.first }.min
    end

    def shared
      @shared ||= histories.map { |history| history.take_while { |date, _close| date <= end_date } }
    end

    def stale? = end_date < @today - Asset::STALE_AFTER_DAYS

    # Like the instrument page, periods count back from today, unless the shared session is too old for that.
    def anchor_base = stale? ? end_date : @today

    def sides
      @sides ||= @assets.zip(shared, histories).map do |asset, history, full|
        Side.new(asset: asset, close: history.last.last, first_date: history.first.first, last_date: full.last.first,
                 year_range: year_range(history))
      end
    end

    def windows
      Assets::ReturnsStripService::WINDOWS.map do |window|
        anchor = window[:anchor].call(anchor_base)
        anchors = shared.map { |history| close_with_a_later_bar(history, anchor) }
        next Window.new(label: window[:label], changes: [nil, nil], gap: gap(anchor)) if anchors.any?(&:nil?)

        changes = shared.zip(anchors).map { |history, close| ((history.last.last - close) / close.to_f) * 100 }
        Window.new(label: window[:label], changes: changes, gap: nil)
      end
    end

    # Same rule as Assets::ReturnsStripService: nil on the last bar, whose return would be a false 0%.
    def close_with_a_later_bar(history, target)
      next_index = history.bsearch_index { |(date, _close)| date > target }
      history[next_index - 1].last if next_index&.positive?
    end

    def gap(anchor) = anchor >= end_date ? :end : :start

    # Same rule as Assets::YearRange, ending at the shared session instead of each asset's own last bar.
    def year_range(history)
      year = history.select { |date, _close| date >= end_date - Assets::YearRange::LOOKBACK_DAYS }
      closes = year.map(&:last)
      return :short if year.first.first > end_date - Assets::YearRange::MIN_HISTORY_DAYS
      return :low if closes.min < Assets::YearRange::MIN_CLOSE

      Assets::YearRange.new(low: closes.min, high: closes.max, close: closes.last)
    end

    def year_range_gap
      sides.find { |side| side.year_range.is_a?(Symbol) }
    end

    def chart_data
      start = end_date.prev_year(CHART_YEARS)
      bars = shared.map { |history| history.select { |date, _close| date >= start }.map { |row| Bar.new(*row) } }
      Charts::DataBuilderService.call(asset: @assets.first, asset_values: bars.first,
                                      comparison_asset: @assets.last, comparison_asset_values: bars.last)
    end
  end
end
