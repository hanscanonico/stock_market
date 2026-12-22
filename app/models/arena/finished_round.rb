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

    def self.ranked(horizon)
      Round.status_settled.where(horizon: horizon).where.not(rank: nil)
    end

    def self.load(horizon, ends_on)
      rounds = ranked(horizon).where(ends_on: ends_on)
      closings = Snapshot.joins(:round).merge(rounds).group("arena_rounds.ends_on").maximum(:date)
      rounds.includes(:agent).order(ends_on: :desc, rank: :asc).group_by(&:ends_on)
            .map { |date, entries| new(entries: entries, closed_on: closings.fetch(date, date)) }
    end
    private_class_method :load

    def initialize(entries:, closed_on:)
      @entries = entries
      @closed_on = closed_on
    end

    def winner
      entries.first
    end

    def started_on
      @started_on ||= entries.map(&:started_on).min
    end

    def beaten_count
      entries.count { |entry| entry.edge_pct&.positive? }
    end

    def joined_late?(entry)
      entry.started_on > started_on
    end

    def closed_late?
      closed_on > ends_on + CLOSING_DAYS
    end

    def previous_ends_on
      self.class.ranked(horizon).where(ends_on: ...ends_on).maximum(:ends_on)
    end

    def next_ends_on
      self.class.ranked(horizon).where("ends_on > ?", ends_on).minimum(:ends_on)
    end
  end
end
