# frozen_string_literal: true

module Articles
  # Peak-to-trough declines on daily closes; an episode ends when the close regains its prior peak.
  class DrawdownsService
    include Callable
    include ArticleDataQueries
    include BelowHighs

    Episode = Data.define(:peak_date, :trough_date, :recovery_date, :depth) do
      def recovered?
        recovery_date.present?
      end
    end
    Result = Data.define(:first_date, :as_of, :series, :threshold, :episodes, :lowest_months) do
      def chart = Charts::BelowHigh.new(lowest_months, threshold: -threshold)
    end

    # Declines from a record close on +since+ or later. +from_first_close+ keeps one that starts at the first close,
    # though it may have begun before.
    def initialize(symbol:, since:, threshold: 20, from_first_close: false)
      @symbol = symbol
      @since = since.is_a?(String) ? Date.parse(since) : since
      @threshold = threshold
      @from_first_close = from_first_close
    end

    def call
      asset = find_assets([@symbol]).first
      return unless asset

      cached("declines", [asset], @symbol, @since, @threshold, @from_first_close) { compute(asset) }
    end

    private

    def compute(asset)
      closes = closes_between(asset, nil, Date.current)
      return if closes.size < 2

      since = @since || closes.first.first
      segments = known_segments(closes)
      earlier, counted = deep_declines(segments).partition { |episode| episode.peak_date < since }
      return if counted.empty?

      drawn_from = [since, *earlier.filter_map(&:recovery_date)].max
      Result.new(first_date: closes.first.first, as_of: closes.last.first, series: series_for(asset),
                 threshold: @threshold, episodes: counted,
                 lowest_months: segments.flat_map { |segment| lowest_months(segment, counted, drawn_from) })
    end

    # On each side of a hole in the history, a decline has an unknown depth or an unknown end.
    def known_segments(closes)
      *earlier, latest = contiguous_segments(closes)
      first, *later = [*earlier.map { |segment| up_to_last_high(segment) }, latest]
      first = from_known_high(first) unless @from_first_close
      [first, *later.map { |segment| from_known_high(segment) }].compact_blank
    end

    def up_to_last_high(segment)
      high = segment.map(&:last).max
      segment.take(segment.rindex { |_, close| close == high } + 1)
    end

    def from_known_high(segment)
      (_, first), *later = segment
      later.drop_while { |_, close| close < first }
    end

    def deep_declines(segments)
      segments.flat_map { |segment| episodes(segment) }.select { |episode| episode.depth <= -@threshold }
    end

    # Apart on each side of a recovery: a fall never hides the one that starts in the month it ends.
    def lowest_months(segment, falls, drawn_from)
      recoveries = falls.filter_map(&:recovery_date)
      below_high(segment).select { |date, _| date >= drawn_from }
                         .slice_when { |_, (date, _)| recoveries.include?(date) }
                         .flat_map { |changes| lowest_of_each_month(changes) }
    end

    def episodes(closes)
      found = []
      peak = trough = closes.first
      closes.each do |bar|
        if bar.last >= peak.last
          found << episode(peak, trough, bar.first) if trough.last < peak.last
          peak = trough = bar
        elsif bar.last < trough.last
          trough = bar
        end
      end
      found << episode(peak, trough, nil) if trough.last < peak.last
      found
    end

    def episode(peak, trough, recovery_date)
      Episode.new(peak_date: peak.first, trough_date: trough.first, recovery_date: recovery_date,
                  depth: ((trough.last / peak.last) - 1) * 100)
    end
  end
end
