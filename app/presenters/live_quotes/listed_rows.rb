# frozen_string_literal: true

module LiveQuotes
  # For a page whose rows go from their last closes to the prices it has +now+, nil while it stays on the closes.
  module ListedRows
    # The newer price of a row, or its last close.
    def listed(row, closed_on = session_date) = now&.price_of(row.symbol) || LastClose.new(closed_on)
    def prices_of(rows, closed_on = session_date) = rows.map { |row| listed(row, closed_on) }
  end
end
