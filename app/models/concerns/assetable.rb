# frozen_string_literal: true

module Assetable
  extend ActiveSupport::Concern

  included do
    has_one :asset, as: :assetable, touch: true, dependent: :destroy, inverse_of: :assetable

    delegate :asset_values, to: :asset
  end

  class_methods do
    def category_name
      raise NotImplementedError, "#{name} must implement .category_name"
    end
  end
end
