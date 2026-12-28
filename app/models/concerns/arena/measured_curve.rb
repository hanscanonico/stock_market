# frozen_string_literal: true

module Arena
  # What a curve is worth: +points+ are its days, each with a value, from one stake.
  module MeasuredCurve
    def values = points.map(&:last)
    def final_value = points.last.last
    def return_pct = Backtest.return_pct(final_value)
    def annual_return_pct = EquityCurve.annual_return_pct(points)
    def max_drawdown = EquityCurve.max_drawdown_pct(points)
  end
end
