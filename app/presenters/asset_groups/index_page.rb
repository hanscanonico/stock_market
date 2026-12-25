# frozen_string_literal: true

module AssetGroups
  # The groups of a kind ranked by the median return of their assets, at the last closes, beside the S&P 500.
  class IndexPage < GroupReturns::BenchmarkedPage
    # The median of fewer assets says little about a group.
    FEWEST = 5

    Row = Data.define(:group, :returns) do
      delegate :name, to: :group
    end

    attr_reader :groups

    delegate :scope, to: :groups

    # +groups+ is StockGroup or EtfGroup.
    def initialize(groups:, **)
      @groups = groups
      super(**)
    end

    private

    def symbols = groups.all.flat_map(&:symbols).uniq
    def changes = @changes ||= member_rows.filter_map { |row| row.returns[period] }

    def member_rows
      @member_rows ||= begin
        assets = result.rows.index_by(&:symbol)
        groups.all.map { |group| Row.new(group: group, returns: medians(assets.values_at(*group.symbols).compact)) }
      end
    end

    def medians(assets)
      PERIODS.index_with do |period|
        changes = assets.filter_map { |asset| asset.returns[period] }
        Median.of(changes) if changes.size >= FEWEST
      end
    end
  end
end
