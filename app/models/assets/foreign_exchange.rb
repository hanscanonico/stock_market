# frozen_string_literal: true

module Assets
  class ForeignExchange < ApplicationRecord
    include Assetable

    # base_currency and quote_currency remain on this table (FX-specific columns)
    def self.category_name = "foreign_exchange"
  end
end
