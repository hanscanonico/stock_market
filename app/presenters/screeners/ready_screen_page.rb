# frozen_string_literal: true

module Screeners
  # The matches of a ready-made screen, or the first of them in the card of the screener's front page.
  class ReadyScreenPage
    FRAME = "ready_screen"
    PREVIEW = 6

    Row = Data.define(:symbol, :name, :value, :live)

    delegate :key, :criteria_params, to: :screen
    delegate :session_date, :stocks_count, to: :@result

    attr_reader :screen

    def self.build(screen:, result: ReadyScreensService.call, limit: nil, live: true)
      new(screen: screen, result: result, limit: limit, live: live)
    end

    # Of +screen+, or of one that has enough matches to show.
    def self.preview(screen = nil)
      result = ReadyScreensService.call
      build(screen: screen || result.example || ReadyScreen::ALL.first, result: result, limit: PREVIEW)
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

    # { screen => how many match }
    def choices = ReadyScreen::ALL.index_with { |choice| @result.count(choice) }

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
    def noted_list = followed.find { it.symbols.any? } || list

    def stale_symbols = followed.flat_map(&:stale_symbols).uniq
    def next_update = followed.filter_map(&:next_update).min

    # What trading on the condition made on every US stock with ten years of prices. Nil until most are tested.
    def study
      return @study if defined?(@study)

      @study = Arena::BuyAndHoldPage.build(Arena::StockResult.tests.where(example_key: screen.strategy))
    end

    # That strategy on an asset everyone knows. Nil until it has run.
    def tested_example
      example = Arena::Example.find(screen.strategy, Arena::TestedIdea::ASSETS.first)
      example if example.result_without_series
    end

    private

    # A card shows no new matches, and asks for no prices to find them.
    def followed = @limit ? [list] : [list, new_matches]

    def all_matches = @result.matches.fetch(screen.slug, [])
  end
end
