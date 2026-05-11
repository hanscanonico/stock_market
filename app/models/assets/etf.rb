# frozen_string_literal: true

module Assets
  class Etf < ApplicationRecord
    include Assetable

    def self.category_name = "etf"
  end
end
