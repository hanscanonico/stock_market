# frozen_string_literal: true

module Screeners
  # A page of a member's matches at current prices, and the assets that have come to match since the last close.
  class LiveScan
    attr_reader :list, :values_now, :new_matches

    # +list+ is a LiveQuotes::PriceList that holds the matches, and +near+ the symbols that could join them.
    def initialize(criteria:, list:, near:)
      @list = list
      @values_now = ValuesNow.build(criteria: criteria, list: list)
      @new_matches = NewMatches.build(criteria: criteria, symbols: near)
    end

    def symbols = list.symbols | new_matches.symbols
    def stale_symbols = list.stale_symbols | new_matches.stale_symbols
    def next_update = [list.next_update, new_matches.next_update].compact.min
  end
end
