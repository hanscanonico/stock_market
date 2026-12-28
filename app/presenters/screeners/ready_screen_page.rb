# frozen_string_literal: true

module Screeners
  class ReadyScreenPage
    Row = Data.define(:symbol, :name, :value, :live)

    delegate :key, :criteria_params, to: :screen
    delegate :session_date, to: :@result

    attr_reader :screen

    def self.build(screen:, result: ReadyScreensService.call, limit: nil, live: true)
      new(screen: screen, result: result, limit: limit, live: live)
    end

    # Without +live+, the prices are those of the close that the matches come from.
    def initialize(screen:, result:, limit:, live:)
      @screen = screen
      @result = result
      @limit = limit
      @live = live
    end

    def matches = @limit ? all_matches.first(@limit) : all_matches

    def total = all_matches.size

    def cut_short? = total > matches.size

    def rows
      prices = list.prices.index_by { |live| live.asset.symbol }
      matches.map { |match| Row.new(**match.to_h, live: prices.fetch(match.symbol)) }
    end

    def list
      @list ||= begin
        symbols = matches.map(&:symbol)
        assets = Asset.where(symbol: symbols).index_by(&:symbol).values_at(*symbols).compact
        LiveQuotes::PriceList.new(assets, live: @live)
      end
    end

    def values_now = @values_now ||= ValuesNow.build(criteria: screen.criteria, list: list)

    def new_matches
      near = @result.near.fetch(screen.slug, [])
      @new_matches ||= NewMatches.build(criteria: screen.criteria, symbols: near) { |rows| screen.sort(rows) }
    end

    # Those whose prices the page shows first, which its note describes.
    def noted_list = list.symbols.any? ? list : new_matches

    def stale_symbols = list.stale_symbols | new_matches.stale_symbols
    def next_update = [list.next_update, new_matches.next_update].compact.min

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
