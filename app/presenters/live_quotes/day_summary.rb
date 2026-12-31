# frozen_string_literal: true

module LiveQuotes
  # How many prices of a list went up and down in their last session, and the largest move.
  class DaySummary
    FEWEST = 3

    # Nil for a list of a few rows, or one whose answers leave rows out.
    def self.of(list)
      return if list.leaves_rows?

      recent = list.prices.select { |price| price.change && recent?(price) }
      new(recent) if recent.size >= FEWEST
    end

    def self.recent?(price) = !price.asset.retired? && price.date.present? && price.date >= Asset.stale_cutoff
    private_class_method :recent?

    def initialize(prices)
      @prices = prices
    end

    def rising = counts[1]
    def falling = counts[-1]
    def unchanged = counts[0]

    # Rates move in points, which don't compare with percentages.
    def largest
      @largest ||= @prices.reject { |price| price.asset.rate? || price.change.round(2).zero? }
                          .max_by { |price| price.change.abs }
    end

    private

    def counts = @counts ||= Hash.new(0).merge(@prices.map { |price| price.change.round(2) <=> 0 }.tally)
  end
end
