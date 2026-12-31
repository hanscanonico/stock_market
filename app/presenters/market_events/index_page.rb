# frozen_string_literal: true

module MarketEvents
  class IndexPage
    # +month+ is a MonthLaterService::Result, nil until it is worked out.
    Row = Data.define(:symbol, :name, :month) do
      def cell(event) = month&.cells&.[](event.slug)
    end
    Question = Data.define(:symbol, :name, :event)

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

    def prepare = questioned.each { MonthLaterService.call(asset: it) }

    def rows
      @rows ||= questioned.map do |asset|
        Row.new(symbol: asset.symbol, name: asset.processed_name, month: MonthLaterService.kept(asset: asset))
      end
    end

    def more_questions
      questioned.flat_map do |found|
        (MarketEvent::INDEXED.fetch(found.symbol) - MarketEvent::COMPARED).map do |event|
          Question.new(symbol: found.symbol, name: found.processed_name, event: event)
        end
      end
    end

    private

    # In the order of config/market_events.yml.
    def questioned = @questioned ||= Asset.in_order_of(:symbol, MarketEvent::INDEXED.keys).to_a
  end
end
