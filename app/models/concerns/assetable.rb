# frozen_string_literal: true

module Assetable
  extend ActiveSupport::Concern

  included do
    has_one :asset, as: :assetable, touch: true, dependent: :destroy, inverse_of: :assetable

    delegate :symbol, :name, :description, :currency, :custom_name, :category,
             :current_price, :current_price_date, :daily_change_percent,
             :asset_values_count, :last_synced_at, :asset_values, :latest_asset_value,
             :processed_name, :to_param, to: :asset
  end

  class_methods do
    def category_name
      raise NotImplementedError, "#{name} must implement .category_name"
    end
  end
end
