# frozen_string_literal: true

module LiveQuotes
  # Stands beside the InstrumentPrices of a list for a row that stays on its last close.
  LastClose = Data.define(:closed_on) do
    def moving? = false
    def extended_today = nil
  end
end
