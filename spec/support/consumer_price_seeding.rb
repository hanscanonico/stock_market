# frozen_string_literal: true

module ConsumerPriceSeeding
  # A level a month from +from+; a nil leaves its month unpublished.
  def store_us_prices(from, levels)
    rows = levels.each_with_index.filter_map do |level, i|
      next unless level

      { series_id: PriceIndex::SERIES.fetch("USD"), month: from >> i, level: level, created_at: Time.current,
        updated_at: Time.current }
    end
    ConsumerPrice.insert_all!(rows)
  end
end

RSpec.configure { |config| config.include ConsumerPriceSeeding }
