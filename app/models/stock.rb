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

  def self.all_defined_symbols # rubocop:disable Metrics/CyclomaticComplexity
    result = []

    all_symbols_by_category.each do |category, symbols|
      symbols.each do |symbol|
        name = case category
               when :stock then SYMBOLS_STOCK_NAMES[symbol]
               when :index then SYMBOLS_INDEX_NAMES[symbol]
               when :foreign_exchange then SYMBOLS_FOREIGN_EXCHANGE_NAMES[symbol]
               when :crypto then SYMBOLS_CRYPTO_NAMES[symbol]
               when :commodity then SYMBOLS_COMMODITY_NAMES[symbol]
               when :interest_rate then SYMBOLS_INTEREST_RATE_NAMES[symbol]
               when :bond then SYMBOLS_BOND_NAMES[symbol]
               end

        result << {
          symbol: symbol,
          name: name,
          category: category.to_s
        }
      end
    end

    result.sort_by { |s| s[:symbol] }
  end

  private

  def set_default_category
    self.category ||= self.class.determine_category(symbol)
  end
end
