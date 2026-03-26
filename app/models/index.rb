# frozen_string_literal: true

class Index < Asset
  scope :search, lambda { |query|
    sanitized_query = "%#{query.downcase}%"
    where(
      "LOWER(symbol) LIKE ? OR LOWER(name) LIKE ?",
      sanitized_query,
      sanitized_query
    )
  }
  scope :recently_synced, -> { order(last_synced_at: :desc) }

  self.table_name = "indexes"

  def self.category_name
    Asset::Category::INDEX
  end
end
