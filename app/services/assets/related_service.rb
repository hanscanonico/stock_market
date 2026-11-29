# frozen_string_literal: true

module Assets
  class RelatedService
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
        break if related.size >= @limit

        related.concat(neighbours(scope.where.not(id: [@asset.id, *related.map(&:id)]), @limit - related.size))
      end
      related
    end

    private

    # Ranked by the number of guides listing both; ties keep the order the guides list them in.
    def co_mentioned
      tally = Article.mentioning(@asset.symbol).flat_map(&:instrument_symbols).excluding(@asset.symbol).tally
      ranked = tally.keys.sort_by.with_index { |symbol, index| [-tally[symbol], index] }
      Asset.where(symbol: ranked).index_by(&:symbol).values_at(*ranked).compact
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
