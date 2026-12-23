# frozen_string_literal: true

module Cac40Stocks
  class IndexPage < GroupReturns::IndexPage
    def risen = changes.count(&:positive?)
    def months = @months ||= MonthPage.months

    private

    def members = Cac40
  end
end
