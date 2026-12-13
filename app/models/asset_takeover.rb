# frozen_string_literal: true

class AssetTakeover < Data.define(:symbol, :closed_on, :cash_per_share)
  def self.load(path)
    YAML.load_file(path, permitted_classes: [Date]).to_h do |symbol, attrs|
      [symbol, new(symbol: symbol, closed_on: Date.iso8601(attrs.fetch("closed_on").to_s),
                   cash_per_share: BigDecimal(attrs.fetch("cash_per_share").to_s))]
    end.freeze
  end

  REGISTRY = load(Rails.root.join("config/symbols/takeovers.yml"))

  def self.closed(symbol, on:)
    takeover = self::REGISTRY[symbol]
    takeover if takeover&.closed_by?(on)
  end

  def self.symbols_closed_by(on)
    self::REGISTRY.values.select { |takeover| takeover.closed_by?(on) }.map(&:symbol)
  end

  def initialize(symbol:, closed_on:, cash_per_share:)
    raise ArgumentError, "#{symbol}: cash_per_share must be positive" unless cash_per_share.positive?

    super
  end

  def closed_by?(on) = closed_on <= on
end
