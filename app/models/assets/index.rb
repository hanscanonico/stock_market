# frozen_string_literal: true

module Assets
  class Index < Base
    self.table_name = "indexes"

    def self.category_name
      Base::Category::INDEX
    end
  end
end
