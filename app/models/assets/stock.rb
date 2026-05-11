# frozen_string_literal: true

module Assets
  class Stock < ApplicationRecord
    include Assetable

    def self.category_name = "stock"
  end
end
