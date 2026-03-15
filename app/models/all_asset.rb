# frozen_string_literal: true

class AllAsset < ApplicationRecord
  self.table_name = "all_assets"

  CATEGORIES = %w[stock crypto index foreign_exchange commodity interest_rate bond etf].freeze

  # This is a database VIEW, so it's read-only
  def readonly?
    true
  end

  scope :search, lambda { |query|
    return all if query.blank?

    sanitized_query = "%#{query.downcase}%"
    where(
      "LOWER(symbol) LIKE ? OR LOWER(name) LIKE ?",
      sanitized_query,
      sanitized_query
    )
  }

  scope :by_type, lambda { |asset_type_string|
    return all if asset_type_string.blank? || asset_type_string == "all"

    where(asset_type: asset_type_string.classify)
  }

  def category
    asset_type.underscore
  end

  def processed_name
    custom_name.presence || name
  end

  # Resolve to the actual concrete model instance
  def to_asset
    raise ArgumentError, "Invalid asset type: #{asset_type}" unless asset_type.in?(Asset.asset_classes.map(&:name))

    asset_type.constantize.find(id)
  end
end
