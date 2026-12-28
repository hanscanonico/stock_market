# frozen_string_literal: true

module Arena
  # The orders that bring holdings back to set parts of the whole, cash included. +worth+ is what each asset held is
  # worth, +targets+ the part that each should be, such as 0.6.
  class MixOrders
    SMALLEST = 1 # dollar

    def initialize(worth:, cash:, targets:)
      @worth = worth
      @whole = cash + worth.values.sum
      @targets = targets
    end

    # { asset => the part of its holding to sell }
    def sales
      gaps.select { |_asset, gap| gap <= -SMALLEST }.to_h { |asset, gap| [asset, -gap / @worth.fetch(asset)] }
    end

    # { asset => dollars }. +cash+ is what there is after the sales, whose costs leave less than all that is missing.
    def purchases(cash:)
      missing = gaps.select { |_asset, gap| gap >= SMALLEST }
      return missing if missing.empty?

      kept = @whole * (1 - @targets.values.sum)
      affordable = ((cash - kept) / missing.values.sum).clamp(0, 1)
      missing.transform_values { |gap| (gap * affordable).floor(2) }.select { |_asset, dollars| dollars >= SMALLEST }
    end

    private

    def gaps
      @gaps ||= (@targets.keys | @worth.keys).index_with do |asset|
        (@whole * @targets.fetch(asset, 0)) - @worth.fetch(asset, 0)
      end
    end
  end
end
