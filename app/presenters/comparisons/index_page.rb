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

    def pair
      return unless first && second && first != second
      # No stock or ETF has a slash in its symbol, and the address of a pair can't hold one.
      raise ActiveRecord::RecordNotFound if "#{first}#{second}".include?("/")

      Pair.for(first, second)
    end

    # Why the two choices have no page, as an i18n key. A symbol we don't follow is left to the page's 404.
    def refusal
      return unless first && second
      return :same if first == second

      :never_together if pair.assets.size == 2 && !pair.shared_session?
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
