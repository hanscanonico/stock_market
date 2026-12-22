# frozen_string_literal: true

module Comparisons
  class IndexPage
    attr_reader :first, :second

    def self.build(first: nil, second: nil)
      new(first: first, second: second)
    end

    def initialize(first:, second:)
      @first = first
      @second = second
    end

    def popular_pairs
      names = Pair.assets.where(symbol: Pair::POPULAR.flat_map(&:symbols)).to_h { |a| [a.symbol, a.processed_name] }
      Pair::POPULAR.select { |pair| pair.symbols.all? { |symbol| names.key?(symbol) } }
                   .map { |pair| [pair, pair.symbols.map { |symbol| names.fetch(symbol) }] }
    end

    def asset_options
      Pair.assets.order(:symbol).map { |asset| ["#{asset.symbol} — #{asset.processed_name}", asset.symbol] }
    end
  end
end
