# frozen_string_literal: true

module AssetGroups
  # The assets of a group at the current prices, beside the S&P 500.
  class ShowPage < GroupReturns::BenchmarkedPage
    include GroupReturns::ComparedNow

    attr_reader :asset_group

    delegate :name, :members, :symbols, :scope, :label, to: :asset_group

    def initialize(asset_group:, **)
      @asset_group = asset_group
      super(**)
    end

    def group = asset_group.slug
    def checked_on = asset_group.class.checked_on
    def others = asset_group.class.all - [asset_group]
    def summary = "asset_groups/summary"
  end
end
