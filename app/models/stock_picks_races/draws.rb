# frozen_string_literal: true

module StockPicksRaces
  # What 1,000 lists of ten of the year's starting members made, lowest first.
  class Draws < Data.define(:changes)
    COUNT = 1_000
    SIZE = 10

    # One draw the year seeds gives the same lists at every close; only a member unpriced at the start changes them.
    def self.of(year, member_changes)
      return if member_changes.size < SIZE

      new(changes: lists(year, member_changes.keys).map { |list| list.sum { member_changes[it] } / SIZE }.sort)
    end

    def self.lists(year, symbols)
      random = Random.new(year)
      Array.new(COUNT) { symbols.sample(SIZE, random: random) }
    end

    def middle = Median.of(changes)
    def low = changes[(changes.size * 0.05).floor]
    def high = changes[(changes.size * 0.95).ceil - 1]
    def beaten_share(change) = changes.count { it < change } * 100.0 / changes.size
  end
end
