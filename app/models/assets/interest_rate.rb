# frozen_string_literal: true

module Assets
  class InterestRate < ApplicationRecord
    include Assetable

    def self.category_name = "interest_rate"
  end
end
