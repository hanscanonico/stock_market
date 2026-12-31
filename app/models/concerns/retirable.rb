# frozen_string_literal: true

# An asset whose symbol is no longer quoted keeps its page and its history.
module Retirable
  extend ActiveSupport::Concern

  included do
    # Both signs: after an outage every last price is old, and only a symbol that is gone leaves config/symbols/.
    scope :retired, lambda {
      stale.where.not(symbol: all_symbols_by_category.values.flatten)
           .or(where(symbol: AssetTakeover.symbols_closed_by(Date.current)))
    }
    scope :still_quoted, -> { where.not(id: retired) }
  end

  def takeover(on: Date.current) = AssetTakeover.closed(symbol, on: on)

  def retired?(on: Date.current)
    takeover(on: on).present? || (current_price_date.present? &&
      current_price_date < self.class.stale_cutoff(on: on) && !self.class.tracked_symbol?(symbol))
  end
end
