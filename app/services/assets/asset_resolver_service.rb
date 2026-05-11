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
      asset = Asset.find_or_initialize_by(symbol: @symbol)
      newly_created = asset.new_record?

      asset.name = @name
      if newly_created
        model_class = Asset.model_class_for_category(@category)
        assetable = model_class.new
        asset.assetable = assetable
        assign_currency(asset, assetable, model_class)
      end
      asset.save!

      { asset: asset, newly_created: newly_created }
    end

    private

    def assign_currency(asset, assetable, _model_class)
      currency_data = Asset.currency_for_symbol(@symbol)
      if currency_data[:base_currency]
        assetable.base_currency = currency_data[:base_currency]
        assetable.quote_currency = currency_data[:quote_currency]
        asset.currency = currency_data[:quote_currency]
      else
        asset.currency = currency_data[:currency]
      end
    end
  end
end
