# frozen_string_literal: true

module ThenAndNow
  # Two stretches laid over each other: the chart, the figures under it and what followed the months as alike.
  class Pair
    MOST_ROWS = 6
    # Below this many spells with a year after them, the page lists them without a share.
    FEWEST_SPELLS = 10

    # +older+ is nil where the older line has stopped. +kind+ is :peak or :low for the older line after the newer
    # one stops.
    Row = Data.define(:session, :newer, :older, :date, :kind)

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

    # At round numbers of sessions and at the last one of the newer line, then the peak of the older one after that
    # if it went higher, and its low after the peak.
    def rows
      step = Charts::Sessions.round_step(compared, most: MOST_ROWS)
      shared = [*(step..compared).step(step), compared].uniq.map { |session| row(session) }
      [*shared, peak, low].compact
    end

    def peak
      return @peak if defined?(@peak)

      session = after.max_by { |index| older.closes[index] }
      @peak = (row(session, :peak) if session && older.closes[session] > older.closes[compared])
    end

    def low
      return @low if defined?(@low)

      session = (((peak&.session || compared) + 1)...older.closes.size).min_by { |index| older.closes[index] }
      @low = (row(session, :low) if session)
    end

    private

    attr_reader :lineup

    def after = ((compared + 1)...older.closes.size)

    def row(session, kind = nil)
      Row.new(session: session, newer: (newer.change_on(session) if session <= newer.sessions),
              older: older.change_on(session), date: older.dates[session], kind: kind)
    end
  end
end
