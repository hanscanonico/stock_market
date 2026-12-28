# frozen_string_literal: true

module Assets
  class IndexPage
    SHORT = 10

    attr_reader :query, :category, :order, :pagy, :assets

    def self.build(params:, paginate:, home: false, short: false)
      new(params: params, paginate: paginate, home: home, short: short)
    end

    def initialize(params:, paginate:, home:, short:)
      @home = home
      @short = short
      @query = params[:search].to_s.squish.presence
      @category = params[:category].presence || "all"
      @order = ListOrder.new(params[:sort], category: category, query: query)
      @pagy, listed = paginate.call(order.apply(Asset.in_category(category)), **{ limit: (SHORT if short?) }.compact)
      @assets = listed.to_a
    end

    def home? = @home && plain?
    def short? = @short && home?

    def plain? = query.nil? && order.sort.nil? && category == "all"

    # The title and the introduction of the home page don't fit another list, so its links open /instruments whole.
    def frame = home? ? "_top" : "assets_content"

    def money_traded
      return @money_traded if defined?(@money_traded)

      @money_traded = Asset.where(id: assets).money_traded.presence
    end

    # Ranked by the change of the last close, so the rows show that one.
    def list = @list ||= LiveQuotes::PriceList.new(assets, live: !order.by_change?, yearly: true)

    def suggestions = @suggestions ||= assets.any? ? [] : SearchSuggestionsService.call(query: query)
  end
end
