# frozen_string_literal: true

module Articles
  # Peak-to-trough declines on daily closes; an episode ends when the close regains its prior peak.
  class DrawdownsService
    include Callable
    include ArticleDataQueries

    Episode = Data.define(:peak_date, :trough_date, :recovery_date, :depth) do
      def recovered?
        recovery_date.present?
      end
    end
    Result = Data.define(:as_of, :series, :threshold, :episodes)

    def initialize(symbol:, since:, threshold: 20)
      @symbol = symbol
      @since = since.is_a?(String) ? Date.parse(since) : since
      @threshold = threshold
    end

    def call
      asset = find_assets([@symbol]).first
      return unless asset

      cached("drawdowns", [asset], @symbol, @since, @threshold) { compute(asset) }
    end

    private

    def compute(asset)
      closes = closes_between(asset, @since, Date.current)
      return if closes.size < 2

      segments = contiguous_segments(closes)
      found = segments.each_with_index.flat_map do |segment, index|
        known_peaks(episodes(segment, ongoing: index == segments.size - 1), segment)
      end
      deep = found.select { |episode| episode.depth <= -@threshold }
      return if deep.empty?

      Result.new(as_of: closes.last.first, series: series_for(asset), threshold: @threshold, episodes: deep)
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
