# frozen_string_literal: true

module Sitemaps
  module InstrumentLists
    # The whole list, then each category that has prices.
    def self.last_dates(newest_bar_dates)
      categories = Asset::CATEGORIES.to_h do |category|
        symbols = Asset.in_category(category).pluck(:symbol)
        ["/instruments?category=#{category}", newest_bar_dates.values_at(*symbols).compact.max]
      end
      { "/instruments" => newest_bar_dates.values.compact.max, **categories }.compact
    end
  end
end
