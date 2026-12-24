# frozen_string_literal: true

module Assets
  # The period a page opens its chart on: that of one of the asset's returns, from the close this return counts from.
  class ChartRange
    DEFAULT = "1y"
    ALL = "all"

    attr_reader :key, :start_date

    # +returns+ are the cells of ReturnsStripService. A period they don't cover comes to a year, or to every price.
    def initialize(asked, returns:)
      starts = Array(returns).to_h { |cell| cell.values_at(:key, :from) }
      @key = [asked.to_s.downcase, DEFAULT].find { |key| key == ALL || starts[key] } || ALL
      @start_date = starts[key]
    end
  end
end
