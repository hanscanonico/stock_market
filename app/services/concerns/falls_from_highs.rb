# frozen_string_literal: true

# Falls of a series of @closes, on @dates, below its highest close since the last fall. A fall is over 20% above its
# lowest close, or back at its high.
module FallsFromHighs
  REBOUND = 1.2

  # Positions in @closes. +over+ is nil while the fall is under way.
  Fall = Data.define(:high, :entry, :low, :over)
  High = Data.define(:date, :close)

  private

  # +to+ is the share of the high at which a fall counts: 0.9 for a fall of 10%.
  def falls(to:)
    found = []
    start = 0
    while (fall = fall_after(start, to))
      found << fall
      break unless fall.over

      start = fall.over
    end
    found
  end

  # That of the fall under way, or else the highest close since the last one.
  def last_high(fall)
    high = fall.over ? (fall.over...@closes.size).max_by { |index| @closes[index] } : fall.high
    High.new(date: @dates[high], close: @closes[high])
  end

  def fall_after(start, share)
    high = start
    entry = (start...@closes.size).find do |index|
      high = index if @closes[index] > @closes[high]
      @closes[index] <= @closes[high] * share
    end
    follow(high, entry) if entry
  end

  def follow(high, entry)
    low = entry
    over = (entry...@closes.size).find do |index|
      low = index if @closes[index] < @closes[low]
      @closes[index] >= [@closes[low] * REBOUND, @closes[high]].min
    end
    Fall.new(high: high, entry: entry, low: low, over: over)
  end
end
