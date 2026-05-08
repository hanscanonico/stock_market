# frozen_string_literal: true

module Assets
  class Base < ApplicationRecord
    self.abstract_class = true

    module Category
      STOCK          = "stock"
      CRYPTO         = "crypto"
      INDEX          = "index"
      FOREIGN_EXCHANGE = "foreign_exchange"
      COMMODITY      = "commodity"
      INTEREST_RATE  = "interest_rate"
      BOND           = "bond"
      ETF            = "etf"
      ALL = [STOCK, CRYPTO, INDEX, FOREIGN_EXCHANGE, COMMODITY, INTEREST_RATE, BOND, ETF].freeze
    end

    include SymbolsNames
    include Assets::Searchable

    has_many :asset_values, class_name: "Assets::Value", as: :asset, dependent: :destroy
    has_one :latest_asset_value, -> { order(date: :desc) },
            class_name: "Assets::Value", as: :asset, inverse_of: :asset, dependent: false

    validates :symbol, presence: true
    validates :name, presence: true

    validate :symbol_uniqueness_within_type

    def processed_name
      custom_name.presence || name
    end

    def category
      self.class.category_name
    end

    def to_param
      symbol
    end

    # Class methods
    class << self
      def category_name
        raise NotImplementedError, "#{name} must implement .category_name"
      end

      def asset_classes
        [Assets::Stock, Assets::Crypto, Assets::Index, Assets::ForeignExchange, Assets::Commodity,
         Assets::InterestRate, Assets::Bond, Assets::Etf]
      end

      def categories
        asset_classes.map(&:category_name)
      end

      def model_class_for_category(cat)
        asset_classes.find { |klass| klass.category_name == cat.to_s }
      end

      def find_by_symbol(symbol)
        asset_classes.each do |klass|
          asset = klass.find_by(symbol: symbol)
          return asset if asset
        end
        nil
      end

      def find_by_symbol!(symbol)
        find_by_symbol(symbol) || raise(ActiveRecord::RecordNotFound, "Couldn't find Asset with symbol=#{symbol}")
      end

      def delete_all_assets
        asset_classes.each(&:delete_all)
      end

      def determine_category(symbol)
        category_for_symbol(symbol)
      end

      def all_defined_symbols # rubocop:disable Metrics/CyclomaticComplexity
        result = []

        all_symbols_by_category.each do |category, symbols|
          symbols.each do |symbol|
            data = case category
                   when :stock then SymbolsNames::StockNames::NAMES[symbol]
                   when :index then SymbolsNames::IndexNames::NAMES[symbol]
                   when :foreign_exchange then SymbolsNames::ForeignExchangeNames::NAMES[symbol]
                   when :crypto then SymbolsNames::CryptoNames::NAMES[symbol]
                   when :commodity then SymbolsNames::CommodityNames::NAMES[symbol]
                   when :interest_rate then SymbolsNames::InterestRateNames::NAMES[symbol]
                   when :bond then SymbolsNames::BondNames::NAMES[symbol]
                   when :etf then SymbolsNames::EtfNames::NAMES[symbol]
                   end

            result << {
              symbol: symbol,
              name: data[:name],
              currency: data[:currency] || data[:quote_currency],
              category: category.to_s
            }
          end
        end

        result.sort_by { |s| s[:symbol] }
      end
    end

    private

    def symbol_uniqueness_within_type
      return if symbol.blank?
      return if self.class.abstract_class? # Skip for abstract class

      duplicate = self.class.where(symbol: symbol).where.not(id: id).exists?
      errors.add(:symbol, :taken) if duplicate
    end
  end
end
