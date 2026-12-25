# frozen_string_literal: true

module Assets
  # What search engines show of an instrument's page, in the words that people type for its category.
  class SearchTexts
    # +first_year+ is that of its first close, nil without any.
    def initialize(asset, first_year:)
      @asset = asset
      @first_year = first_year
    end

    def title = text("title")
    def description = text("description")

    private

    def text(part)
      I18n.t("seo.asset.#{part}.#{kind}", name: @asset.processed_name, symbol: symbol, year: @first_year)
    end

    def kind
      return "unpriced" unless @first_year

      @asset.retired? ? "retired" : @asset.category
    end

    # EUR/USD, as people write it.
    def symbol
      return @asset.symbol unless @asset.category == "foreign_exchange"

      @asset.assetable.then { |pair| [pair.base_currency, pair.quote_currency].join("/") }
    end
  end
end
