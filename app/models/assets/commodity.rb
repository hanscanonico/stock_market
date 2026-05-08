# frozen_string_literal: true

module Assets
  class Commodity < Base
    def self.category_name
      Base::Category::COMMODITY
    end
  end
end
