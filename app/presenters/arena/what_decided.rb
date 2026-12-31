# frozen_string_literal: true

module Arena
  # What decided a finished round: each agent's best and worst purchase, its return without the best one, what its
  # costs took, and the sentence that sums them up (docs/adr/0054-what-decided-a-round.md).
  class WhatDecided
    # +kind+ is :one_purchase when the winner's best purchase made more than its whole gain, :spread when it made
    # less, and :lost when the winner lost money. +costliest+ is the round's worst purchase, unless already told.
    Verdict = Data.define(:kind, :winner, :purchases, :shared_with, :costliest)
    Costliest = Data.define(:round, :purchase)

    def self.build(finished_round) = new(finished_round)

    def initialize(finished_round)
      @finished_round = finished_round
      @by_round = RoundPurchases.of(finished_round.entries)
    end

    # In the order of the standings, for the agents that bought something.
    def rows = @rows ||= @finished_round.entries.filter_map { |entry| @by_round[entry] }.select(&:best)

    delegate :any?, to: :rows

    def kept = @kept ||= FirstPurchases.of(@finished_round.entries)

    # The agents whose holdings have no settled value, whose purchases can't add up to their result.
    def unvalued = @unvalued ||= @finished_round.entries.reject { |entry| @by_round.key?(entry) }

    # Why there is no verdict: the winner's holdings have no value, or it traded nothing.
    def silence
      return if verdict

      if unvalued.include?(winner_round) then :unvalued
      elsif winner.purchases.empty? then :no_trades
      end
    end

    def verdict
      return @verdict if defined?(@verdict)

      @verdict = (Verdict.new(kind:, winner: winner.round, purchases: winner, shared_with:, costliest:) if kind)
    end

    def winner_round = @finished_round.winner

    private

    def winner = @by_round[winner_round]

    def kind
      return if winner&.best.nil?

      gain = winner.result
      if gain.positive? then winner.best.result > gain ? :one_purchase : :spread
      elsif gain.negative? then :lost
      end
    end

    # The other agents whose best purchase was the same asset, and made money too.
    def shared_with
      return [] if kind == :lost

      rows.excluding(winner).select { |row| row.best.asset == winner.best.asset && row.best.result.positive? }
          .map(&:round)
    end

    def costliest
      row = rows.min_by { |purchases| [purchases.worst.result, purchases.round.rank] }
      return if row.nil? || !row.worst.result.negative? || (kind == :lost && row == winner)

      Costliest.new(round: row.round, purchase: row.worst)
    end
  end
end
