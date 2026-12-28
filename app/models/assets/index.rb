# frozen_string_literal: true

module Assets
  class Index < ApplicationRecord
    include Assetable

    self.table_name = "indexes"
  end
end
