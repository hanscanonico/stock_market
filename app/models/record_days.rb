# frozen_string_literal: true

# The stocks and coins that have a page of their best and worst days.
module RecordDays
  class << self
    def all = Stock::ALL + Coin::ALL
    def find(symbol) = all.find { |asset| asset.symbol == symbol }
  end
end
