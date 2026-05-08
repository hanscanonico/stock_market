# frozen_string_literal: true

module Assets
  class Stock < Base
    def self.category_name
      Base::Category::STOCK
    end
  end
end
