# frozen_string_literal: true

module MarketEvents
  class IndexPage
    # +cells+ are those of MonthLaterService, nil until they are worked out.
    Row = Data.define(:asset, :cells) do
      def cell(event) = cells&.[](event.slug)
    end
    Question = Data.define(:asset, :event)

    attr_reader :symbol, :event

    def self.build(symbol: nil, event: nil) = new(symbol: symbol, event: event)

    def self.assets = Asset.where.not(assetable_type: "Assets::InterestRate")

    # As typed, or in capitals.
    def self.find_asset(symbol)
      assets.where(symbol: [symbol, symbol.upcase]).min_by { it.symbol == symbol ? 0 : 1 }
    end

    def initialize(symbol:, event:)
      @symbol = symbol
      @event = MarketEvent.find(event)
    end

    # Where a question from the form has its page, if both of its choices exist.
    def asset
      return if symbol.blank?

      @asset ||= self.class.find_asset(symbol.to_s)
    end

    # One asset that fails leaves the others to be worked out.
    def prepare
      questioned.each do |asset|
        MonthLaterService.call(asset: asset)
      rescue StandardError => e
        Rails.logger.error("The past moves of #{asset.symbol} failed: #{e.class}: #{e.message}")
        Sentry.capture_exception(e, extra: { symbol: asset.symbol })
      end
    end

    def rows
      @rows ||= questioned.map { Row.new(asset: it, cells: MonthLaterService.kept(asset: it)) }
    end

    def more_questions
      questioned.flat_map do |found|
        (MarketEvent::INDEXED.fetch(found.symbol) - MarketEvent::COMPARED).map do |event|
          Question.new(asset: found, event: event)
        end
      end
    end

    private

    # In the order of config/market_events.yml.
    def questioned = @questioned ||= Asset.in_order_of(:symbol, MarketEvent::INDEXED.keys).to_a
  end
end
