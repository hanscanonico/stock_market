# frozen_string_literal: true

module Charts
  # Two lines laid over each other from the session they start on, on one plain scale of the change in %. Across, the
  # sessions since the start, not dates. Places are in % of the box.
  class Sessions
    SIZE = 100.0
    MOST_STEPS = 4
    MOST_POINTS = 500
    MOST_READINGS = 150
    MOST_NAMES = 6
    ROUND_STEPS = [50, 100, 250, 500, 1_000, 2_500, 5_000, 10_000].freeze

    Reading = Data.define(:session, :newer, :older, :across)

    # The smallest round number of sessions that marks +count+ sessions +most+ times at most.
    def self.round_step(count, most:) = ROUND_STEPS.find { |sessions| count / sessions <= most } || ROUND_STEPS.last

    # +newer+ and +older+ are the changes in % since the start at each session. The older line may go on further.
    def initialize(newer, older)
      @newer = newer
      @older = older
    end

    def newer_line = path(@newer, 0..(@newer.size - 1))
    def older_line = path(@older, 0..([@newer.size, @older.size].min - 1))

    # Where the older line goes on after the newer one stops, if it does.
    def older_after
      return @older_after if defined?(@older_after)

      @older_after = (path(@older, (@newer.size - 1)..(@older.size - 1)) if @older.size > @newer.size)
    end

    def levels = scale.round_values(scale.round_step(MOST_STEPS)).map { Level.new(value: it, height: height_of(it)) }

    # [[session, % across]] at round numbers of sessions, from the start.
    def names
      step = self.class.round_step(last, most: MOST_NAMES)
      (0..last).step(step).map { |session| [session, across(session)] }
    end

    # The start, one session every few up to the end of each line, and the last of each.
    def readings
      step = (last / MOST_READINGS.to_f).ceil
      sessions = [*(0..last).step(step), @newer.size - 1, last].uniq.sort
      sessions.map do |session|
        Reading.new(session: session, newer: @newer[session], older: @older[session], across: across(session))
      end
    end

    private

    def last = [@newer.size, @older.size].max - 1

    # Every few sessions, and the highest and the lowest so that no peak is cut off.
    def path(changes, sessions)
      step = (last / MOST_POINTS.to_f).ceil
      kept = [*sessions.step(step), sessions.last, *sessions.minmax_by { changes[it] }].uniq.sort
      "M#{kept.map { |session| "#{across(session)},#{height_of(changes[session])}" }.join(' ')}"
    end

    def across(session) = (session * SIZE / [last, 1].max).round(2)
    def height_of(change) = scale.height_of(change)
    def scale = @scale ||= Scale.new([0.0, *@newer, *@older], least: 10, height: SIZE)
  end
end
