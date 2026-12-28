# frozen_string_literal: true

module Arena
  # For what shows the stored +test+ of a strategy beside simply holding.
  module BesideHolding
    # The stake with its rules and simply held, at the end of each month.
    def chart
      own, held = [test.equity, test.benchmark].map(&:to_h)
      month_ends = (own.keys & held.keys).index_by { |day| day.first(7) }.values
      Charts::Growth.new([[test.starts_on, [Backtest::STAKE.to_f] * 2],
                          *month_ends.map { |day| [day.to_date, [own[day], held[day]]] }])
    end
  end
end
