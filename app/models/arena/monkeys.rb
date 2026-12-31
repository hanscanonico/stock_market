# frozen_string_literal: true

module Arena
  # 1,000 random books of a round's first day, held to its end: what luck alone made (docs/adr/0046-arena-monkeys.md).
  class Monkeys
    DRAWS = 1_000
    PLACES = StrategyRegistry::TOP_N[:default]
    LOW = DRAWS / 20
    MEDIAN = DRAWS / 2
    HIGH = DRAWS * 19 / 20
    ONE_PCT = DRAWS / 100
    TIE = 1e-4 # percentage points: a round's return has four decimals

    # +opening+ is { asset => its USD price on the first day }, with PLACES of them at least.
    def initialize(opening, seed:)
      random = Random.new(seed)
      pool = opening.keys.sort_by(&:id)
      @stake = Round::STARTING_CASH.to_f
      @books = Array.new(DRAWS) do
        pool.sample(PLACES, random: random).map { |asset| [asset.id, shares(asset, opening.fetch(asset))] }
      end
    end

    # In percent, worst first, from { asset id => USD price }.
    def returns(prices)
      @books.map { |book| ((book.sum { |id, shares| shares * prices.fetch(id) } / @stake) - 1) * 100 }.sort
    end

    # The 5%, 50% and 95% lines, as Arena::MonkeyBand keeps them.
    def self.line(returns) = returns.values_at(LOW, MEDIAN, HIGH).map { |pct| pct.round(4) }

    def self.place(returns, return_pct)
      MonkeyPlace.new(beaten: returns.bsearch_index { |pct| pct >= return_pct - TIE } || returns.size)
    end

    # The chance that luck alone puts at least one of +agents+ independent ones ahead of 95% of their monkeys.
    def self.one_above_by_luck(agents) = 1 - ((HIGH.to_f / DRAWS)**agents)

    private

    # Bought in equal parts at the same cost as an agent's purchase; nothing is charged at the end.
    def shares(asset, price)
      FeeSchedule.buy(cash: @stake / PLACES, close: price, fees: FeeSchedule.for(asset.category)).shares.to_f
    end
  end
end
