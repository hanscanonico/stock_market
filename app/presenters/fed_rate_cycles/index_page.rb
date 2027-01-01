# frozen_string_literal: true

module FedRateCycles
  class IndexPage
    KINDS = TurnsService::KINDS
    # The opening compares the latest turn at its longest horizon reached with the others, then a year or two later.
    LATER = %i[year two_years].freeze
    RECESSIONS = "https://www.nber.org/research/business-cycle-dating"

    def self.build = new

    delegate :first_date, :as_of, :horizons, :luck, :questions, to: :result, allow_nil: true

    def result = @result ||= TurnsService.call
    def last_date = as_of

    def turns(kind) = result.turns.select { it.kind == kind }
    def kinds = KINDS.select { turns(it).any? }
    def first_year(kind) = turns(kind).first.decision.date.year
    def last_decision(kind) = turns(kind).last.decision.date
    # A chart needs an earlier turn beside the latest, or one before the first close of a new turn of its kind.
    def charted = kinds.select { turns(it).many? || (pending? && it == kind) }
    def rows(kind) = result.rows.fetch(kind)
    def row(kind, horizon) = rows(kind).find { it.horizon == horizon }

    # The decision of the last turn of all, the one under way, and its figures: nil until the close it starts from.
    def current = FedMeetings.turns.last
    def latest = result.turns.find { it.decision == current }
    delegate :kind, to: :current
    def pending? = latest.nil?
    def started? = !pending? && latest.sessions.positive?

    # The longest horizon the latest turn has reached, nil before the first.
    def reached
      known = latest&.changes&.rindex(&:itself)
      horizons.keys[known] if known
    end

    # The first of LATER beyond the horizon reached that earlier turns of the same kind have reached.
    def later
      LATER.find do |horizon|
        horizons.keys.index(horizon) > horizons.keys.index(reached || :month) && row(kind,
                                                                                     horizon).cases.total.positive?
      end
    end

    def change_at(found, horizon) = found.changes[horizons.keys.index(horizon)]

    # As EventOutcome counts: higher above zero, lower otherwise, however it rounds.
    def lower_at?(horizon) = !change_at(latest, horizon).positive?

    # The earlier turns of the latest one's kind on its side after +horizon+.
    def alike(horizon)
      outcome = row(kind, horizon).cases
      lower_at?(horizon) ? outcome.total - outcome.rises : outcome.rises
    end

    # The switch opens on the kind of the turn under way.
    def opening_kind = charted.include?(kind) ? kind : charted.sole

    # The latest line stands out, or none while the new turn of this kind has no close yet.
    def chart(kind)
      found = turns(kind)
      names = line_names(found)
      lines = found.zip(names).to_h { |turn, name| [name, turn.line] }
      Charts::NamedLines.new(window: horizons[:two_years], lines: lines, chosen: (names.last unless awaited?(kind)))
    end

    def awaited?(kind) = pending? && kind == self.kind
    def chart_day(kind) = awaited?(kind) ? current.date : last_decision(kind)

    def last_change = FedMeetings.changes.last
    # Decisions already taken whose rate isn't entered yet.
    def missing = FedMeetings::ALL.select { it.rate.nil? && it.date < Date.current }

    def first_change = FedMeetings.changes.first
    def first_turn = FedMeetings.turns.first
    def sources = FedMeetings::SOURCES

    private

    # Each line by its year, or by its month too where two turns of the kind share a year.
    def line_names(found)
      years = found.map { it.date.year }
      found.map { |turn| years.count(turn.date.year) > 1 ? I18n.l(turn.date, format: "%b %Y") : turn.date.year.to_s }
    end
  end
end
