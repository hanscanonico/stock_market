# frozen_string_literal: true

module Indicators
  # A series' value on an asset's evaluated bar; nil when the series has none there.
  Reading = Data.define(:bar_date, :value)
end
