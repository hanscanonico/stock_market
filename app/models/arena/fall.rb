# frozen_string_literal: true

module Arena
  # From the highest close so far to the lowest one before that high is reached again, on +back_on+ if it was.
  # The changes are from the high: to the low, and to the close of +back_on+, often a little above the high.
  Fall = Data.define(:high_on, :low_on, :back_on, :change_pct, :back_pct) do
    # +points+ are [date, value] in order; +at_least+ is in percent.
    def self.all_in(points, at_least:)
      highs = stretches(points)
      highs.zip(highs.drop(1)).filter_map do |(high, *below), following|
        low = below.min_by(&:last)
        next unless low

        change_pct, back_pct = [low, following&.first].map { |point| point && change(high.last, point.last) }
        next if change_pct > -at_least

        new(high_on: high.first, low_on: low.first, back_on: following&.dig(0, 0), change_pct: change_pct,
            back_pct: back_pct)
      end
    end

    # Rounded as displayed: a strategy that stays invested differs from holding by float noise only.
    def self.change(from, to) = ((to - from) * 100.0 / from).round(2)

    # Each new high with the closes below it. A flat price counts once: weekends repeat the close of Friday.
    def self.stretches(points)
      changing = points.chunk_while { |before, after| before.last == after.last }.map(&:first)
      high = nil
      changing.each_with_object([]) do |point, found|
        next found.last << point if high && point.last < high

        high = point.last
        found << [point]
      end
    end
    private_class_method :stretches
  end
end
