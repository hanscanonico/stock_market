# frozen_string_literal: true

# Falls of an index below its highest close since the last fall, from @closes on @dates. A fall is over 20% above its
# lowest close, or back at its high.
module FallsFromHighs
  include BelowHighs

  REBOUND = 1.2

  # Positions in @closes. +over+ is nil while the fall is under way.
  Fall = Data.define(:high, :entry, :low, :over)
  High = Data.define(:date, :close)

  # The highest close that makes a fall: +share+ is 0.9 for one of 10%. 1205.88.ceil(2) is 1205.89 in floats.
  def self.entry_level(high, share) = (high * share).round(6).to_d.floor(2).to_f

  # The lowest close that ends it.
  def self.exit_level(high, low) = [(low * REBOUND).round(6).to_d.ceil(2).to_f, high].min

  private

  # Indexes are quoted in whole cents, and the source's closes are a few ten-thousandths off.
  def read(bars)
    @dates, closes = bars.transpose
    @closes = closes&.map { |close| close.to_f.round(2) }
  end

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

  # Counted from the highs that the falls start from: a new count begins where each one is over.
  def lowest_months(falls)
    bars = @dates.zip(@closes)
    counts = [0, *falls.filter_map(&:over), bars.size].each_cons(2).map { |from, to| bars[from...to] }
    counts.flat_map { |count| lowest_of_each_month(below_high(count)) }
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
      @closes[index] <= FallsFromHighs.entry_level(@closes[high], share)
    end
    follow(high, entry) if entry
  end

  def follow(high, entry)
    low = entry
    over = (entry...@closes.size).find do |index|
      low = index if @closes[index] < @closes[low]
      @closes[index] >= FallsFromHighs.exit_level(@closes[high], @closes[low])
    end
    Fall.new(high: high, entry: entry, low: low, over: over)
  end
end
