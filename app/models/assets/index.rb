# frozen_string_literal: true

module Assets
  class Index < ApplicationRecord
    include Assetable

    # DAX is quoted as the fund of that symbol, and nothing we found says whether ^XAX counts them.
    WITH_DIVIDENDS = %w[DAX ^BVSP ^GDAXI ^SP500TR ^XAX].freeze

    self.table_name = "indexes"
  end
end
