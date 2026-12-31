# frozen_string_literal: true

module CrossEmails
  # The cross after the last one, among the closes after the last one known: those of the page the visitor read.
  module AwaitedCross
    def self.of(asset)
      result = Articles::AverageCrossesService.call(symbol: asset.symbol) if asset
      return {} unless result

      { golden: result.next_cross_golden?, after_date: result.as_of }
    end
  end
end
