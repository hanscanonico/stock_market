# frozen_string_literal: true

module Arena
  # The day whose closes a live run traded most assets at: early runs carried the date of the next one.
  # See docs/adr/0019-arena-benchmark.md.
  module PricedDay
    DATED_RIGHT_SINCE = Date.new(2026, 11, 23)

    def self.for(date) = date < DATED_RIGHT_SINCE ? date - 1 : date
  end
end
