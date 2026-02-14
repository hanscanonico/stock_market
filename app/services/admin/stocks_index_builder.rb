# frozen_string_literal: true

module Admin
  class StocksIndexBuilder
    attr_reader :symbols, :categories, :selected_category

    def initialize(category_filter: nil)
      @category_filter = category_filter
    end

    def call
      build_symbols_list
      apply_category_filter
      load_categories
      self
    end

    private

    attr_reader :category_filter

    def build_symbols_list
      all_defined_symbols = Stock.all_defined_symbols
      stocks_in_db = Stock.all.index_by(&:symbol)

      @symbols = all_defined_symbols.map do |symbol_data|
        stock = stocks_in_db[symbol_data[:symbol]]

        {
          symbol: symbol_data[:symbol],
          name: symbol_data[:name],
          category: symbol_data[:category],
          synced: stock.present?,
          last_synced_at: stock&.last_synced_at,
          stock_values_count: stock&.stock_values_count || 0,
          stock_id: stock&.id,
          custom_name: stock&.custom_name
        }
      end
    end

    def apply_category_filter
      return unless category_filter.present? && category_filter != "all"

      @symbols = @symbols.select { |s| s[:category] == category_filter }
    end

    def load_categories
      @categories = Stock.categories.keys.map(&:to_s)
      @selected_category = category_filter || "all"
    end
  end
end
