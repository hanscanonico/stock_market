# frozen_string_literal: true

module FedRateCycles
  class IndexPage
    KINDS = TurnsService::KINDS
    # The opening compares the latest turn at its longest horizon reached with the others, then a year or two later.
    LATER = %i[year two_years].freeze
    RECESSIONS = "https://www.nber.org/research/business-cycle-dating"

    def self.build = new

    delegate :first_date, :as_of, :horizons, to: :result, allow_nil: true

    def result = @result ||= TurnsService.call
    def last_date = as_of

    def turns(kind) = result.turns.select { it.kind == kind }
    def kinds = KINDS.select { turns(it).any? }
    def first_year(kind) = turns(kind).first.decision.date.year
    def last_decision(kind) = turns(kind).last.decision.date
    # A chart needs an earlier turn beside the latest.
    def charted = kinds.select { turns(it).many? }
    def rows(kind) = result.rows.fetch(kind)
    def row(kind, horizon) = rows(kind).find { it.horizon == horizon }

    # The last turn of all, the one under way.
    def latest = result.turns.last

    # The longest horizon the latest turn has reached, nil before the first.
    def reached
      known = latest.changes.rindex(&:itself)
      horizons.keys[known] if known
    end

    # The first of LATER beyond the horizon reached that earlier turns of the same kind have reached.
    def later
      LATER.find do |horizon|
        horizons.keys.index(horizon) > horizons.keys.index(reached || :month) &&
          row(latest.kind, horizon).cases.total.positive?
      end
    end

    def change_at(found, horizon) = found.changes[horizons.keys.index(horizon)]

    # The turns of the latest one's kind that were on the same side of their start as it, after +horizon+.
    def alike(horizon)
      lower = change_at(latest, horizon).negative?
      outcome = row(latest.kind, horizon).cases
      lower ? outcome.total - outcome.rises : outcome.rises
    end

    def chart(kind)
      found = turns(kind)
      lines = found.to_h { [it.date.year.to_s, it.line] }
      Charts::NamedLines.new(window: horizons[:two_years], lines: lines, chosen: found.last.date.year.to_s)
    end

    def last_change = FedMeetings.changes.last
    # Decisions already taken whose rate isn't entered yet.
    def missing = FedMeetings::ALL.select { it.rate.nil? && it.date < Date.current }

    def first_change = FedMeetings.changes.first
    def first_turn = FedMeetings.turns.first
    def sources = FedMeetings::SOURCES
  end
end
