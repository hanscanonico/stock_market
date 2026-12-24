# frozen_string_literal: true

module Arena
  module Median
    # Nil without values.
    def self.of(values)
      middle = values.sort.values_at((values.size - 1) / 2, values.size / 2)
      middle.sum.quo(2) if values.any?
    end
  end
end
