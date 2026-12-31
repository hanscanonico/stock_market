# frozen_string_literal: true

require "digest"

module Arena
  # Sets the rounds that start and end together against the same 1,000 monkeys (docs/adr/0046-arena-monkeys.md): the
  # band of each day they were valued and the place of each round. Once all have settled, the band closes for good.
  class MonkeysService
    include Callable

    # [horizon, started_on, ends_on] of every group of rounds whose band is still open, or not there yet.
    def self.due
      closed = MonkeyBand.closed.pluck(:horizon, :started_on, :ends_on)
      Round.where(horizon: Agent::HORIZONS).distinct.order(:ends_on, :horizon, :started_on)
           .pluck(:horizon, :started_on, :ends_on) - closed
    end

    # +fx_rates+ is an Arena::Replay::FxRates that covers the rounds' days, shared by the groups of one run.
    def initialize(horizon:, started_on:, ends_on:, fx_rates:)
      @band = MonkeyBand.find_or_initialize_by(horizon: horizon, started_on: started_on, ends_on: ends_on)
      @fx_rates = fx_rates
    end

    # Nil without a round to place, or without enough assets to draw from.
    def call
      return @band if @band.closed?
      return if rounds.empty? || standings.empty?

      returns = returns_by_day or return
      save(returns)
      @band
    end

    private

    # A retired agent's open round never settles, so it doesn't keep the band open.
    def rounds
      @rounds ||= begin
        all = Round.where(horizon: @band.horizon, started_on: @band.started_on, ends_on: @band.ends_on)
                   .includes(:agent).to_a
        all.select { |round| round.status_settled? || round.agent.active? }
      end
    end

    def closing? = rounds.none?(&:status_open?)

    def standings = @standings ||= Standing.of(rounds)

    # { day a round was valued => the day of the closes it was valued at }
    def days
      @days ||= Snapshot.where(arena_round_id: rounds.map(&:id)).distinct.order(:date).pluck(:date)
                        .index_with { |day| PricedDay.for(day) }
    end

    # { day => the monkeys' returns }, at the closes each day of the run was valued at.
    def returns_by_day
      start = PricedDay.for(@band.started_on)
      pool = pool_on(start)
      prices = MonkeyPrices.new(pool, days: [start, *days.values].uniq, fx_rates: @fx_rates)
      opening = prices.on(start)
      return if opening.size < Monkeys::PLACES

      monkeys = Monkeys.new(pool.select { |asset| opening.key?(asset.id) }.index_with { |asset| opening[asset.id] },
                            seed: seed)
      days.transform_values { |priced| monkeys.returns(prices.on(priced)) }
    end

    # What the agents could have picked: an asset added later comes with a history that looks back in hindsight.
    def pool_on(start)
      UniverseService.new(as_of: start).tradeable.where(created_at: ...@band.started_on.next_day.beginning_of_day).to_a
    end

    # Every agent of the rounds meets the same monkeys, and each run draws the same ones again.
    def seed = Digest::SHA256.hexdigest([@band.horizon, @band.started_on, @band.ends_on].join("-")).to_i(16)

    def save(returns)
      MonkeyBand.transaction do
        @band.update!(lines: returns.to_h { |day, pcts| [day.iso8601, Monkeys.line(pcts)] },
                      closed_on: (days.keys.last if closing?))
        standings.each_value { |standing| place(standing, returns) }
      end
    end

    def place(standing, returns)
      round = standing.round
      beaten = Monkeys.place(returns.fetch(standing.on), standing.return_pct.to_f).beaten
      round.update_columns(monkeys_beaten: beaten) unless round.monkeys_beaten == beaten
    end
  end
end
