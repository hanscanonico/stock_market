# frozen_string_literal: true

module MarketEvents
  class IndexPage
    # The questions on an asset that search engines may index.
    Questions = Data.define(:symbol, :name, :events)

    attr_reader :symbol, :event

    def self.build(symbol: nil, event: nil) = new(symbol: symbol, event: event)

    def self.assets = Asset.where.not(assetable_type: "Assets::InterestRate")

    def initialize(symbol:, event:)
      @symbol = symbol
      @event = MarketEvent.find(event)
    end

    # Where a question from the form has its page, if both of its choices exist.
    def asset
      return if symbol.blank?

      @asset ||= self.class.assets.find_by(symbol: symbol.to_s) || self.class.assets.find_by(symbol: symbol.to_s.upcase)
    end

    # In the order of config/market_events.yml.
    def questions
      names = Asset.where(symbol: MarketEvent::INDEXED.keys).to_h { |found| [found.symbol, found.processed_name] }
      MarketEvent::INDEXED.filter_map do |found, events|
        Questions.new(symbol: found, name: names[found], events: events) if names[found]
      end
    end
  end
end
