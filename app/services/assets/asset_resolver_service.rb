# frozen_string_literal: true

module Assets
  class AssetResolverService
    include Callable

    def initialize(symbol:, name:, category:)
      @symbol = symbol
      @name = name
      @category = category
    end

    def call
      model_class = Assets::Base.model_class_for_category(@category)
      asset = model_class.find_or_initialize_by(symbol: @symbol)
      newly_created = asset.new_record?

      asset.name = @name
      assign_currency(asset, model_class) if newly_created
      asset.save!

      { asset: asset, newly_created: newly_created }
    end

    private

    def assign_currency(asset, model_class)
      currency_data = model_class.currency_for_symbol(@symbol)
      if currency_data[:base_currency]
        asset.base_currency = currency_data[:base_currency]
        asset.quote_currency = currency_data[:quote_currency]
      else
        asset.currency = currency_data[:currency]
      end
    end
  end
end
