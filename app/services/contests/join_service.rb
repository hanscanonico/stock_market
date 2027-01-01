# frozen_string_literal: true

module Contests
  # Under the contest's lock, so that two friends joining at the same moment can't make it 31.
  class JoinService
    include Callable

    # +consented+: whether this browser accepted analytics. A member's join counts as nobody's too (ADR 0008).
    def initialize(contest:, attributes:, consented:)
      @contest = contest
      @attributes = attributes
      @consented = consented
    end

    def call
      player = ContestPlayer.new(contest: @contest, **@attributes)
      @contest.with_lock do
        next player.errors.add(:base, :full, count: Contest::MAX_PLAYERS) if @contest.full?

        player.save
      end
      track if player.persisted?
      player
    end

    private

    def track
      Funnel::TrackService.call(user: nil, consented: @consented, event: :contest_joined,
                                properties: { players: @contest.players.count })
    end
  end
end
