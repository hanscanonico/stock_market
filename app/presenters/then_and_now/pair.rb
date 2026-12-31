# frozen_string_literal: true

module ThenAndNow
  # Two stretches laid over each other: the chart, the figures under it and what followed the months as alike.
  class Pair
    MOST_ROWS = 6
    # A deep fall is 20% below the highest close since the session reached, as on the bear markets page.
    DEEP_FALL = 0.8
    MOST_LEGS = 3
    # A rise smaller than this would read as +0%.
    LEAST_RISE = 1.005
    # Below this many spells with a year after them, the page lists them without a share.
    FEWEST_SPELLS = 10

    # +kind+ is :peak or :low for a leg of the older line, or :end. +drop+: % a :low is below the high before it;
    # +below_top+: an earlier close of the line was higher than where the leg starts.
    Row = Data.define(:session, :newer, :older, :date, :kind, :drop, :made_up, :below_top)

    attr_reader :ready, :newer_asset, :older_asset

    delegate :likeness, :without_likeness, :months, :compared, :newer, :older, to: :lineup

    def initialize(lineup:, newer_asset:, older_asset:, ready: nil)
      @lineup = lineup
      @newer_asset = newer_asset
      @older_asset = older_asset
      @ready = ready
    end

    def same_asset? = newer_asset == older_asset
    def top? = ready&.top? || false
    def chart = @chart ||= Charts::Sessions.new(newer.changes, older.changes)
    def last_date = newer.dates.last

    # The session of the older line on the day the newer one stops.
    def older_last_date = older.dates[newer.sessions]

    # Both at the last session the two lines share.
    def newer_change = newer.change_on(compared)
    def older_change = older.change_on(compared)
    def older_date = older.dates[compared]

    # :unlike when the two lines are too little alike to count months by, :none when no month was as alike.
    def months_state
      if months.nil? then :unlike
      elsif months.alike.zero? then :none
      else :some
      end
    end

    def followed_spells = months.spells.count(&:followed?)
    def enough_spells? = followed_spells >= FEWEST_SPELLS

    # Whether most of the alike months looked as much like a plain rise, which the page then says.
    def mostly_straight? = months.straight_share.to_f >= 50

    # At round numbers of sessions and at the last one of the newer line, then the legs of the older one after it.
    def rows
      step = Charts::Sessions.round_step(compared, most: MOST_ROWS)
      shared = [*(step..compared).step(step), compared].uniq.map { |session| row(session) }
      [*shared, *legs, end_row].compact
    end

    # What the older line did after the session reached, in order. Past MOST_LEGS, only its deepest fall and its last
    # one not made up.
    def legs
      return all_legs unless shortened?

      lows = all_legs.select { it.kind == :low }
      [lows.max_by(&:drop), lows.reject(&:made_up).last].compact.uniq.sort_by(&:session)
    end

    def shortened? = all_legs.size > MOST_LEGS

    # Where the older line stops, unless a leg ends there.
    def end_row
      last = closes.size - 1
      row(last, :end) if last > compared && all_legs.last&.session != last
    end

    private

    attr_reader :lineup

    def closes = older.closes

    # Each rise to a new high and the low of each deep fall before it made up the loss.
    def all_legs
      @all_legs ||= [].tap do |legs|
        from = compared
        while from
          fall = deep_fall_after(from)
          legs << rise_after(from, before: fall)
          legs << fall_low(fall) if fall
          from = fall && recovery_after(fall)&.pred
        end
        legs.compact!
      end
    end

    def tops = @tops ||= closes.each_with_object([]) { |close, tops| tops << [tops.last || close, close].max }

    def highs
      @highs ||= closes.each_with_index.with_object([]) do |(close, session), highs|
        highs << (session > compared ? [highs.last, close].max : close)
      end
    end

    def deep_fall_after(from)
      ((from + 1)...closes.size).find { |session| closes[session] <= highs[session] * DEEP_FALL }
    end

    def recovery_after(fall) = ((fall + 1)...closes.size).find { |session| closes[session] >= highs[fall] }

    def rise_after(from, before:)
      session = ((from + 1)...(before || closes.size)).max_by { |index| closes[index] }
      return unless session && closes[session] >= highs[from] * LEAST_RISE

      row(session, :peak, below_top: tops[from] > highs[from])
    end

    def fall_low(fall)
      recovery = recovery_after(fall)
      session = (fall...(recovery || closes.size)).min_by { |index| closes[index] }
      row(session, :low, drop: (1 - closes[session].fdiv(highs[fall])) * 100, made_up: !recovery.nil?,
                         below_top: tops[fall] > highs[fall])
    end

    def row(session, kind = nil, drop: nil, made_up: nil, below_top: nil)
      Row.new(session: session, newer: (newer.change_on(session) if session <= newer.sessions),
              older: older.change_on(session), date: older.dates[session], kind: kind, drop: drop, made_up: made_up,
              below_top: below_top)
    end
  end
end
