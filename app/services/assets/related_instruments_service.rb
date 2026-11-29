# frozen_string_literal: true

module Assets
  class RelatedInstrumentsService
    LIMIT = 8

    def self.call(asset:, limit: LIMIT)
      new(asset: asset, limit: limit).call
    end

    def initialize(asset:, limit:)
      @asset = asset
      @limit = limit
    end

    def call
      related = co_mentioned.first(@limit)
      peer_scopes.each do |scope|
        remaining = @limit - related.size
        break if remaining.zero?

        related.concat(neighbours(scope.where.not(id: [@asset.id, *related.map(&:id)]), remaining))
      end
      related
    end

    private

    def co_mentioned
      Asset.in_symbol_order(Article.co_mentioned_symbols(@asset.symbol))
    end

    def peer_scopes
      category = Asset.where(assetable_type: @asset.assetable_type)
      [category.where(currency: @asset.currency), category]
    end

    # Alphabetical successors, wrapping, so every instrument is linked from the one before it.
    def neighbours(scope, count)
      after = scope.where("symbol > ?", @asset.symbol).order(:symbol).limit(count).to_a
      after + scope.where(symbol: ...@asset.symbol).order(:symbol).limit(count - after.size).to_a
    end
  end
end
