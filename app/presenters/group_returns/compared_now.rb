# frozen_string_literal: true

module GroupReturns
  # For a BenchmarkedPage at the current prices. Beside an index at yesterday's, they can't be compared with it: the
  # sentence then stays on the closes.
  module ComparedNow
    include CurrentPrices

    def compared_at_close? = now.present? && !now.same_day?
    def summary_known? = super && now.same_day?

    private

    def compared_rows = compared_at_close? ? result.rows : super
  end
end
