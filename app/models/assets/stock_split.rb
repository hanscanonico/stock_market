# frozen_string_literal: true

module Assets
  # A split as investors quote it: 10-for-1, 3-for-2, or 1-for-8 for a reverse split.
  StockSplit = Data.define(:new_shares, :old_shares) do
    # Nil for any other ratio: the source also records spin-offs as splits, such as 1.281.
    def self.from_ratio(ratio)
      return new(new_shares: 3, old_shares: 2) if ratio * 2 == 3
      return new(new_shares: ratio.to_i, old_shares: 1) if ratio >= 2 && ratio.frac.zero?

      reverse_from_ratio(ratio) if ratio.positive? && ratio < 1
    end

    def self.reverse_from_ratio(ratio)
      old_shares = (1 / ratio).round
      return if old_shares > self::MOST_OLD_SHARES || (BigDecimal(1) / old_shares).round(4) != ratio

      new(new_shares: 1, old_shares: old_shares)
    end
    private_class_method :reverse_from_ratio

    def reverse? = new_shares < old_shares

    # False while the source has dated the split but not yet rescaled the closes before it.
    def rescaled?(close_before:, close:)
      move = Math.log(close_before / close)
      move.abs < (move - Math.log(Rational(new_shares, old_shares))).abs
    end
  end

  # Ratios are stored with four decimals, too few to tell 1-for-101 from 1-for-102.
  StockSplit::MOST_OLD_SHARES = 100
end
