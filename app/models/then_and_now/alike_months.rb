# frozen_string_literal: true

module ThenAndNow
  # The month-ends whose last closes look at least as much like a target as a pair of lines does, and what followed
  # them a year later, beside what followed any month-end (docs/adr/0057-then-and-now.md).
  class AlikeMonths
    # Until June 1952 New York also traded on Saturdays, which the closes lack: a run of closes then spans more days.
    FIVE_DAY_WEEKS = Date.new(1952, 6, 2)

    # +after+ is an EventOutcome a year later, over the months of the spell that have one.
    Spell = Data.define(:first_date, :last_date, :months, :after) do
      def followed? = after.total.positive?
    end
    # +after_alike+ and +after_any+ are EventOutcomes a year later. +straight+ counts the alike month-ends that look as
    # much like a straight line going up.
    Result = Data.define(:first_date, :months, :alike, :spells, :after_alike, :after_any, :straight) do
      def straight_share
        straight * 100.0 / alike if alike.positive?
      end
    end

    # +bars+ are [date, close], the oldest first, and +holes+ the sessions that follow a hole in them. +excluded+ is
    # the range of sessions of the target among them, if any: sharing sessions with it would make a month look alike.
    def self.of(bars:, target:, threshold:, year:, holes: [], excluded: nil)
      new(bars:, target:, threshold:, year:, holes:, excluded:).result
    end

    def initialize(bars:, target:, threshold:, year:, holes:, excluded:)
      @dates = bars.map(&:first)
      @closes = bars.map(&:last)
      @target = Likeness.normalized(target)
      @threshold = threshold.round(2)
      @year = year
      @holes = holes
      @excluded = excluded
      @sessions = target.size - 1
    end

    # Nil when no month-end has enough closes before it.
    def result
      ends = month_ends.select { |session| comparable?(session) }
      return if ends.empty? || @target.nil?

      alike = ends.select { |session| alike?(Likeness.against(@target, @closes, from: session - @sessions)) }
      Result.new(first_date: @dates[ends.first], months: ends.size, alike: alike.size, spells: spells(alike),
                 after_alike: year_later(alike), after_any: year_later(ends),
                 straight: alike.count { |session| alike?(straight_likeness(session - @sessions)) })
    end

    private

    # The last close of each month, but for the month of the last close, which may not be over.
    def month_ends
      (0...(@dates.size - 1)).reject { |session| @dates[session].month == @dates[session + 1].month }
    end

    def comparable?(session)
      first = session - @sessions
      first >= 0 && @dates[first] >= FIVE_DAY_WEEKS && !hole_within?(first, session) &&
        !shares_sessions?(first, session)
    end

    def shares_sessions?(first, last) = @excluded&.then { |range| first <= range.end && last >= range.begin }

    def alike?(likeness) = likeness.present? && likeness.round(2) >= @threshold

    # The correlation of the run from +first+ with a straight line, from running sums, as each alike month needs one.
    def straight_likeness(first)
      count = @sessions + 1
      sum, squares, weighted = [sums, square_sums, weighted_sums].map do |running|
        running[first + count] - running[first]
      end
      spread = squares - (sum * sum / count)
      products = weighted - (first * sum) - (@sessions / 2.0 * sum)
      (products / Math.sqrt(spread * count * ((count * count) - 1) / 12.0)).clamp(-1.0, 1.0)
    end

    def sums = @sums ||= running(@closes)
    def square_sums = @square_sums ||= running(@closes.map { it * it })
    def weighted_sums = @weighted_sums ||= running(@closes.each_with_index.map { |close, session| close * session })
    def running(values) = values.each_with_object([0.0]) { |value, totals| totals << (totals.last + value) }

    # A spell ends after a year without an alike month-end.
    def spells(sessions)
      sessions.slice_when { |before, after| after - before > @year }.map do |spell|
        Spell.new(first_date: @dates[spell.first], last_date: @dates[spell.last], months: spell.size,
                  after: year_later(spell))
      end
    end

    def year_later(sessions)
      changes = sessions.filter_map do |session|
        later = session + @year
        (((@closes[later] / @closes[session]) - 1) * 100).round(9) if later < @closes.size && !hole_within?(session,
                                                                                                            later)
      end
      EventOutcome.of(changes)
    end

    def hole_within?(first, last) = @holes.any? { |hole| hole > first && hole <= last }
  end
end
