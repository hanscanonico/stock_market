# frozen_string_literal: true

class Stock < ApplicationRecord
  include SymbolsNames

  has_many :stock_values, dependent: :destroy
  has_one :latest_stock_value, -> { order(date: :desc) }, class_name: "StockValue", inverse_of: :stock, dependent: false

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
  scope :by_category, ->(cat) { where(category: cat) if cat.present? && cat != "all" }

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
               when :stock then SymbolsNames::StockNames::NAMES[symbol]
               when :index then SymbolsNames::IndexNames::NAMES[symbol]
               when :foreign_exchange then SymbolsNames::ForeignExchangeNames::NAMES[symbol]
               when :crypto then SymbolsNames::CryptoNames::NAMES[symbol]
               when :commodity then SymbolsNames::CommodityNames::NAMES[symbol]
               when :interest_rate then SymbolsNames::InterestRateNames::NAMES[symbol]
               when :bond then SymbolsNames::BondNames::NAMES[symbol]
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
