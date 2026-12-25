# frozen_string_literal: true

module Screeners
  # The first matches of each ready-made screen. The page asks for their prices together, as for one list.
  class ReadyPreviews
    ROWS = 5

    delegate :session_date, to: :@result

    def self.build = new(ReadyScreensService.call)

    def initialize(result)
      @result = result
    end

    def pages
      @pages ||= ReadyScreen::ALL.map { |screen| ReadyScreenPage.build(screen: screen, result: @result, limit: ROWS) }
    end

    def symbols = lists.flat_map(&:symbols)
    def stale_symbols = lists.flat_map(&:stale_symbols)
    def next_update = lists.filter_map(&:next_update).min
    def common_close = LiveQuotes::PriceList.common_day(lists.flat_map(&:prices).map(&:closed_on))

    # Whether an RSI here comes and goes with the session.
    def followed? = pages.any? { |page| page.values_now.followed? }

    private

    def lists = pages.map(&:list)
  end
end
