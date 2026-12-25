# frozen_string_literal: true

module StockGroups
  # The stocks of a StockGroup at the current prices, beside the S&P 500.
  class ShowPage < GroupReturns::BenchmarkedPage
    include GroupReturns::ComparedNow

    delegate :name, :members, :symbols, to: :@stock_group

    def initialize(stock_group:, **)
      @stock_group = stock_group
      super(**)
    end

    def group = @stock_group.slug
    def others = StockGroup::ALL.values.without(@stock_group)
    def summary = "stock_groups/summary"
  end
end
