# frozen_string_literal: true

module Screeners
  class ReadyScreenPage
    delegate :key, :criteria_params, to: :screen
    delegate :session_date, to: :@result

    attr_reader :screen

    def self.build(screen:, result: ReadyScreensService.call, limit: nil)
      new(screen: screen, result: result, limit: limit)
    end

    def initialize(screen:, result:, limit:)
      @screen = screen
      @result = result
      @limit = limit
    end

    def matches = @limit ? all_matches.first(@limit) : all_matches

    def total = all_matches.size

    def cut_short? = total > matches.size

    # [[match, its newest price]]
    def priced_matches(list)
      prices = list.prices.index_by { |live| live.asset.symbol }
      matches.map { |match| [match, prices.fetch(match.symbol)] }
    end

    def list = @list ||= self.class.price_list(matches)

    def values_now = @values_now ||= ValuesNow.build(criteria: screen.criteria, list: list)

    def self.price_list(matches)
      symbols = matches.map(&:symbol)
      LiveQuotes::PriceList.new(Asset.where(symbol: symbols).index_by(&:symbol).values_at(*symbols).compact)
    end

    def other_screens = ReadyScreen::ALL - [screen]

    private

    # The matches are kept until the next sync, and an asset can go in the meantime.
    def all_matches
      @all_matches ||= @result.matches.fetch(screen.slug, []).then do |found|
        existing = Asset.where(symbol: found.map(&:symbol)).pluck(:symbol)
        found.select { |match| existing.include?(match.symbol) }
      end
    end
  end
end
