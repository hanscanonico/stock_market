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
    Result = Data.define(:first_date, :as_of, :series, :threshold, :episodes, :lowest_months)

    # +from_first_close+ keeps a decline that starts at the first close, though it may have begun before.
    def initialize(symbol:, since:, threshold: 20, from_first_close: false)
      @symbol = symbol
      @since = since.is_a?(String) ? Date.parse(since) : since
      @threshold = threshold
      @from_first_close = from_first_close
    end

    def call
      asset = find_assets([@symbol]).first
      return unless asset

      cached("drawdowns", [asset], @symbol, @since, @threshold, @from_first_close) { compute(asset) }
    end

    private

    def compute(asset)
      closes = closes_between(asset, @since, Date.current)
      return if closes.size < 2

      segments = contiguous_segments(closes)
      declines = segments.each_with_index.flat_map do |segment, index|
        found = episodes(segment, ongoing: index == segments.size - 1)
        @from_first_close && index.zero? ? found : known_peaks(found, segment)
      end
      deep = declines.select { |episode| episode.depth <= -@threshold }
      return if deep.empty?

      Result.new(first_date: closes.first.first, as_of: closes.last.first, series: series_for(asset),
                 threshold: @threshold, episodes: deep,
                 lowest_months: segments.flat_map { |segment| lowest_months(segment, deep) })
    end

    # Apart on each side of a recovery: a fall never hides the one that starts in the month it ends.
    def lowest_months(segment, falls)
      recoveries = falls.filter_map(&:recovery_date)
      below_high(segment).slice_when { |_, (date, _)| recoveries.include?(date) }
                         .flat_map { |changes| lowest_of_each_month(changes) }
    end

    # A decline still open when a hole in the history starts has an unknown end, so only the last segment keeps one.
    def episodes(closes, ongoing:)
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
      found << episode(peak, trough, nil) if ongoing && trough.last < peak.last
      found
    end

    # A decline from a segment's first bar may have begun earlier, out of view, so its depth is unknown.
    def known_peaks(found, segment)
      found.reject { |episode| episode.peak_date == segment.first.first }
    end

    def episode(peak, trough, recovery_date)
      Episode.new(peak_date: peak.first, trough_date: trough.first, recovery_date: recovery_date,
                  depth: ((trough.last / peak.last) - 1) * 100)
    end
  end
end
