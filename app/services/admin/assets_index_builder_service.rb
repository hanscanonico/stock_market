# frozen_string_literal: true

module Admin
  class AssetsIndexBuilderService
    include Callable

    Result = Data.define(:symbols, :categories, :selected_category, :sync_category, :search_query)

    def initialize(category_filter: nil, search_query: nil)
      @category_filter = category_filter
      @search_query = search_query
    end

    def call
      build_symbols_list
      apply_category_filter
      apply_search_filter
      load_categories
      Result.new(symbols: @symbols, categories: @categories, selected_category: @selected_category,
                 sync_category: @sync_category, search_query: @search_query || "")
    end

    private

    attr_reader :category_filter, :search_query

    def build_symbols_list
      all_defined_symbols = Assets::Base.all_defined_symbols
      assets_in_db = load_all_assets_from_db

      @symbols = all_defined_symbols.map do |symbol_data|
        asset = assets_in_db[symbol_data[:symbol]]

        {
          symbol: symbol_data[:symbol],
          name: symbol_data[:name],
          category: symbol_data[:category],
          synced: asset.present?,
          last_synced_at: asset&.last_synced_at,
          asset_values_count: asset&.asset_values_count || 0,
          asset_id: asset&.id,
          custom_name: asset&.custom_name
        }
      end
    end

    def load_all_assets_from_db
      assets = {}

      Assets::Base.asset_classes.each do |klass|
        klass.find_each do |asset|
          assets[asset.symbol] = asset
        end
      end

      assets
    end

    def apply_category_filter
      return unless category_filter.present? && category_filter != "all"

      @symbols = @symbols.select { |s| s[:category] == category_filter }
    end

    def apply_search_filter
      return if search_query.blank?

      q = search_query.downcase
      @symbols = @symbols.select { |s| s[:symbol].downcase.include?(q) || s[:name].downcase.include?(q) }
    end

    def load_categories
      @categories = Assets::All::CATEGORIES
      @selected_category = category_filter || "all"
      @sync_category = @categories.include?(category_filter) ? category_filter : nil
    end
  end
end
