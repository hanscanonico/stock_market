# frozen_string_literal: true

module Assets
  class Bond < ApplicationRecord
    include Assetable

    def self.category_name = "bond"
  end
end
