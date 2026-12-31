# frozen_string_literal: true

module ThenAndNow
  # How alike two runs of closes are: the correlation of their closes. 1.00 is the same shape, whatever the size of
  # the move, so a rise of 10% and one of 300% along the same path are as alike as can be.
  module Likeness
    # Nil for a run that never moves, whose shape is no shape.
    def self.of(closes, others) = against(normalized(others), closes)

    # Centered and scaled to a length of 1, so that the sum of its products with a run is that run's correlation
    # with it, once the run is divided by its own spread.
    def self.normalized(closes)
      mean = closes.sum / closes.size
      centered = closes.map { it - mean }
      spread = Math.sqrt(centered.sum { it * it })
      centered.map { it / spread } unless spread.zero?
    end

    # +target+ comes from normalized. The run is the closes from +from+, as many as +target+ has.
    def self.against(target, closes, from: 0)
      return unless target

      sum = squares = products = 0.0
      index = 0
      while index < target.size
        close = closes[from + index]
        sum += close
        squares += close * close
        products += close * target[index]
        index += 1
      end
      spread = squares - (sum * sum / target.size)
      (products / Math.sqrt(spread)).clamp(-1.0, 1.0) if spread.positive?
    end
  end
end
