# frozen_string_literal: true

module Assets
  # The order in which the bars of one date close: Asia-Pacific, Europe, the Americas, then currencies and futures,
  # whose day ends after New York's, then coins at midnight UTC (docs/adr/0068-watched-instruments.md).
  module CloseOrder
    ASIA_PACIFIC = %w[AUD CNY HKD INR JPY KRW NZD SGD TWD].freeze
    EUROPE = %w[CHF DKK EUR GBP GBp NOK PLN SEK].freeze
    AFTER_NEW_YORK = %w[foreign_exchange commodity].freeze

    RANKS = Concurrent::Map.new # a replay asks for every asset on every day

    def self.rank(asset)
      RANKS.compute_if_absent([asset.assetable_type, asset.currency]) do
        next 4 if asset.category == "crypto"
        next 3 if AFTER_NEW_YORK.include?(asset.category)
        next 0 if ASIA_PACIFIC.include?(asset.currency)

        EUROPE.include?(asset.currency) ? 1 : 2
      end
    end

    # Whether the close of +asset+ on a date comes after that of +other+ on the same date.
    def self.later?(asset, than:) = rank(asset) > rank(than)
  end
end
