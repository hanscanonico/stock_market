# frozen_string_literal: true

class Stock < ApplicationRecord
  has_many :stock_values, dependent: :destroy

  validates :symbol, presence: true, uniqueness: true
  validates :name, presence: true

  scope :by_index, ->(index_name) { where(index: index_name) }
  scope :search, lambda { |query|
    sanitized_query = "%#{query.downcase}%"
    where(
      "LOWER(symbol) LIKE ? OR LOWER(name) LIKE ? OR LOWER(index) LIKE ?",
      sanitized_query,
      sanitized_query,
      sanitized_query
    )
  }
  scope :recently_synced, -> { order(last_synced_at: :desc) }

  def latest_stock_value
    stock_values.latest.first
  end

  def processed_name
    custom_name.presence || name
  end
end
