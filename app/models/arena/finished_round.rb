# frozen_string_literal: true

module Arena
  # The settled rounds of one horizon that ended together, best first.
  class FinishedRound
    # A round closes at the first price after its last day, so a longer wait means the Arena was down.
    CLOSING_DAYS = 7

    attr_reader :entries, :closed_on

    delegate :horizon, :ends_on, to: :winner

    def self.recent(horizon, limit:)
      load(horizon, ranked(horizon).distinct.order(ends_on: :desc).limit(limit).pluck(:ends_on))
    end

    def self.find(horizon, ends_on)
      load(horizon, ends_on).first || raise(ActiveRecord::RecordNotFound)
    end

    # { [horizon, ends_on] => the day its last agent closed } for every round that has a page.
    def self.closing_dates
      Snapshot.joins(:round).merge(ranked(Agent::HORIZONS)).group("arena_rounds.horizon", "arena_rounds.ends_on")
              .maximum(:date)
    end

    def self.ranked(horizon)
      Round.status_settled.where(horizon: horizon).where.not(rank: nil)
    end

    def self.load(horizon, ends_on)
      rounds = ranked(horizon).where(ends_on: ends_on)
      valued_on = Snapshot.joins(:round).merge(rounds).distinct.order(:date).pluck("arena_rounds.ends_on", :date)
                          .group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
      unsettled = running(horizon).where(ends_on: ends_on).distinct.pluck(:ends_on)
      rounds.includes(:agent).order(ends_on: :desc, rank: :asc).group_by(&:ends_on).map do |date, entries|
        new(entries: entries, valued_on: valued_on.fetch(date, [date]), provisional: unsettled.include?(date))
      end
    end
    private_class_method :load

    # A retired agent's open round never settles, so it doesn't count.
    def self.running(horizon)
      Round.status_open.where(horizon: horizon).joins(:agent).merge(Agent.active)
    end

    def initialize(entries:, valued_on:, provisional:)
      @entries = entries
      @valued_on = valued_on
      @closed_on = valued_on.last
      @provisional = provisional
    end

    # One of its agents has yet to settle, after a failed turn: the standings can still change.
    def provisional? = @provisional

    def winner
      entries.first
    end

    delegate :started_on, :due_on, :benchmark_return_pct, to: :first_entrant

    # Its S&P 500 return covers the whole round; a late joiner's starts later.
    def first_entrant
      @first_entrant ||= entries.min_by(&:started_on)
    end

    def priced_a_session_back? = started_on < PricedDay::DATED_RIGHT_SINCE

    def monkeys? = entries.any?(&:monkeys_beaten)

    def beaten_count
      entries.count { |entry| entry.edge_pct&.positive? }
    end

    def updated_at
      entries.map(&:updated_at).max
    end

    def joined_late?(entry)
      entry.started_on > started_on
    end

    # Its first agents joined after the round was due to begin: the Arena had just opened, or had been down.
    def began_late? = !first_entrant.whole?

    def closed_late?
      closed_on > ends_on + CLOSING_DAYS
    end

    # One that lasted past the round's end only made it close late.
    def outage
      return @outage if defined?(@outage)

      @outage = Outage.longest_in(@valued_on.select { |date| date <= ends_on })
    end

    def previous_ends_on
      self.class.ranked(horizon).where(ends_on: ...ends_on).maximum(:ends_on)
    end

    def next_ends_on
      self.class.ranked(horizon).where("ends_on > ?", ends_on).minimum(:ends_on)
    end
  end
end
