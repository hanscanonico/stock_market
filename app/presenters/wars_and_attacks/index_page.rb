# frozen_string_literal: true

module WarsAndAttacks
  class IndexPage
    # The horizons the list of cases shows, of CasesService's.
    LISTED = %i[session month quarter year].freeze
    ANSWERED = %i[month year].freeze
    # New York traded on Saturday mornings until then, and the closes held lack those sessions.
    SATURDAYS_UNTIL = Date.new(1952, 6, 1)

    def self.build = new

    delegate :first_date, :as_of, :rows, :figures, :cases, to: :result, allow_nil: true

    def result = @result ||= CasesService.call
    def last_date = as_of
    def newest_first = cases.reverse
    def row(horizon) = rows.find { it.horizon == horizon }
    def listed_rows = rows.select { LISTED.include?(it.horizon) }
    def listed_changes(found) = found.changes.values_at(*listed_indexes)
    def listed_indexes = @listed_indexes ||= rows.each_index.select { LISTED.include?(rows[it].horizon) }
    def lists = WarList::LISTS.values
    delegate :left_out, to: :WarList

    def named_by(list) = cases.count { it.event.lists.include?(list) }

    def latest = cases.last
    def earlier = cases[...-1]

    def chart
      @chart ||= Charts::Ages.new(window: year, others: earlier.map(&:line), chosen: latest.line)
    end

    def year = rows.last.sessions
    def latest_sessions = latest.line.size - 1
    def latest_change = latest.line.last - 1

    # Those that began less than a year after the one before.
    def overlapping = cases.each_cons(2).count { |before, found| found.date < before.date.next_year }

    # The cases with a period not over yet: their year, and so the way back, is the last to end.
    def under_way = cases.select { it.back.nil? }

    # Those whose clock starts on a Friday when the Saturday's close, missing here, came before the news too.
    def before_lost_saturdays
      cases.select { it.date < SATURDAYS_UNTIL && it.date.friday? && it.event.started_by?(it.date + 1) }
    end

    # Those whose next session came more than a weekend after the clock started.
    def after_closed_days = cases.select { it.next_date && (it.next_date - it.date) > 4 }
  end
end
