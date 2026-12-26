# frozen_string_literal: true

module Comparisons
  # Two symbols and the one address they share at /compare/:slug.
  Pair = Data.define(:first, :second) do
    def self.parse(slug)
      symbols = slug.to_s.split(/-vs-/i)
      symbols.map { |symbol| SymbolsNames::Successors.current(symbol.upcase) } if symbols.size == 2
    end

    # A dot in a symbol marks an exchange outside the US, where some ETFs are also priced in dollars.
    def self.assets
      Asset.where(assetable_type: %w[Assets::Stock Assets::Etf], currency: "USD").where.not("symbol LIKE '%.%'")
    end

    def self.for(*symbols)
      popular = Pair::POPULAR.find { |pair| pair.symbols.sort == symbols.sort }
      popular || new(*symbols.sort)
    end

    def self.popular_with(*symbols)
      pairs = Pair::POPULAR.select { |pair| pair.symbols.intersect?(symbols) }
      followed = assets.where(symbol: pairs.flat_map(&:symbols)).pluck(:symbol)
      pairs.select { |pair| (pair.symbols - followed).empty? }
    end

    def symbols = [first, second]
    def assets = self.class.assets.where(symbol: symbols)

    def shared_session?
      Assets::Value.where(asset: assets).group(:date).having("COUNT(*) = 2").exists?
    end

    def slug = symbols.join("-vs-").downcase
    def to_param = slug
    def popular? = Pair::POPULAR.include?(self)
  end

  Pair::POPULAR = YAML.load_file(Rails.root.join("config/compare_pairs.yml"))
                      .map { |slug| Pair.new(*slug.upcase.split("-VS-")) }.freeze
end
