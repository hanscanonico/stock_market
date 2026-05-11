# frozen_string_literal: true

module Assets
  class Commodity < ApplicationRecord
    include Assetable

    def self.category_name = "commodity"
  end
end
