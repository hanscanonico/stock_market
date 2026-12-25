# frozen_string_literal: true

module StockGroups
  # The groups ranked by the median return of their stocks, at the last closes, beside the S&P 500.
  class IndexPage < GroupReturns::BenchmarkedPage
    # The median of fewer stocks says little about an industry.
    FEWEST = 5

    Row = Data.define(:group, :returns) do
      delegate :name, to: :group
    end

    private

    def symbols = StockGroup.all.flat_map(&:symbols).uniq
    def changes = @changes ||= member_rows.filter_map { |row| row.returns[period] }

    def member_rows
      @member_rows ||= begin
        stocks = result.rows.index_by(&:symbol)
        StockGroup.all.map { |group| Row.new(group: group, returns: medians(stocks.values_at(*group.symbols).compact)) }
      end
    end

    def medians(stocks)
      PERIODS.index_with do |period|
        changes = stocks.filter_map { |stock| stock.returns[period] }
        Median.of(changes) if changes.size >= FEWEST
      end
    end
  end
end
