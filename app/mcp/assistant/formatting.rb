# frozen_string_literal: true

module Assistant
  module Formatting
    private

    # Adding zero makes 0.0 of the -0.0 that a tiny loss rounds to.
    def rounded(value) = value && (value.to_f.round(2) + 0.0)
    def helpers = ApplicationController.helpers

    # +curve+ is an Arena::MeasuredCurve.
    def figures_of(curve)
      { return_percent: rounded(curve.return_pct), return_percent_a_year: rounded(curve.annual_return_pct),
        largest_fall_percent: rounded(curve.max_drawdown), ended_with_usd: rounded(curve.final_value) }.compact
    end
  end
end
