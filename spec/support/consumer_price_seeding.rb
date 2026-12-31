# frozen_string_literal: true

module ConsumerPriceSeeding
  # A level a month from +from+; a nil is a month the office never published.
  def store_us_prices(from, levels)
    rows = levels.each_with_index.map do |level, i|
      { series_id: PriceIndex::SERIES.fetch("USD"), month: from >> i, level: level, created_at: Time.current,
        updated_at: Time.current }
    end
    ConsumerPrice.insert_all!(rows)
  end
end

RSpec.configure { |config| config.include ConsumerPriceSeeding }
