# frozen_string_literal: true

module Assets
  class ForeignExchange < Base
    def self.category_name
      Base::Category::FOREIGN_EXCHANGE
    end
  end
end
