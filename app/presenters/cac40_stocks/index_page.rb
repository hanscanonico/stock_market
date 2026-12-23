# frozen_string_literal: true

module Cac40Stocks
  class IndexPage < GroupReturns::IndexPage
    def risen = changes.count(&:positive?)

    private

    def members = Cac40
  end
end
