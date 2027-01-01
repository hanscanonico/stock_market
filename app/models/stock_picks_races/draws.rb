# frozen_string_literal: true

module StockPicksRaces
  # What 1,000 random lists of members made, lowest first: ten of the year's starting members for the race.
  class Draws < Data.define(:changes)
    COUNT = 1_000
    SIZE = 10

    # One draw the year seeds gives the same lists at every close; only a member unpriced at the start changes them.
    def self.of(seed, member_changes, size: SIZE)
      return if member_changes.size < size

      new(changes: lists(seed, member_changes.keys, size:).map { |list| list.sum { member_changes[it] } / size }.sort)
    end

    def self.lists(seed, symbols, size: SIZE)
      random = Random.new(seed)
      Array.new(COUNT) { symbols.sample(size, random: random) }
    end

    def middle = Median.of(changes)
    def low = changes[(changes.size * 0.05).floor]
    def high = changes[(changes.size * 0.95).ceil - 1]
    def beaten_share(change) = changes.count { it < change } * 100.0 / changes.size
  end
end
