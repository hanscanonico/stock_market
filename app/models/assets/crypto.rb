# frozen_string_literal: true

module Assets
  class Crypto < ApplicationRecord
    include Assetable

    def self.category_name = "crypto"
  end
end
