# frozen_string_literal: true

class Stock < ApplicationRecord
  include SymbolsNames

  has_many :stock_values, dependent: :destroy

  enum :category, {
    stock: "stock",
    index: "index",
    foreign_exchange: "foreign_exchange",
    crypto: "crypto",
    commodity: "commodity",
    interest_rate: "interest_rate",
    bond: "bond"
  }, prefix: true

  validates :symbol, presence: true, uniqueness: true
  validates :name, presence: true
  validates :category, presence: true

  before_validation :set_default_category, on: :create

  scope :search, lambda { |query|
    sanitized_query = "%#{query.downcase}%"
    where(
      "LOWER(symbol) LIKE ? OR LOWER(name) LIKE ?",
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

  def self.determine_category(symbol)
    category_for_symbol(symbol)
  end

  private

  def set_default_category
    self.category ||= self.class.determine_category(symbol)
  end
end
