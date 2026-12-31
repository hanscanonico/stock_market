# frozen_string_literal: true

module Letters
  # The S&P 500 against the fall a letter waits for, on the stored closes and by the rule of the pages of corrections
  # and of bear markets.
  class Fall
    SYMBOL = "^GSPC"
    SOURCES = {
      10 => [Assets::CorrectionsService, Corrections::IndexPage::SP500_SINCE],
      20 => [Assets::BearMarketsService, BearMarkets::IndexPage::SP500_SINCE]
    }.freeze

    attr_reader :size

    # The date of the newest close that has happened, stored or not: a fall that it starts was known when writing.
    def self.last_close_on(now = Time.current)
      day = NewYorkSession.last_trading_day(now.in_time_zone(NewYorkSession.zone).to_date)
      NewYorkSession.new(day).closes_at > now ? NewYorkSession.last_trading_day(day - 1) : day
    end

    def initialize(size)
      @size = size
    end

    def result
      return @result if defined?(@result)

      @result = service.call(symbol: SYMBOL, since: SOURCES.fetch(size).last)
    end

    def entered_on = last_fall&.entered_on
    def under_way? = last_fall.present? && !last_fall.over

    # The highest close that starts the next fall. Nil while one is under way.
    def line = (FallsFromHighs.entry_level(result.high.close, entry) if result && !under_way?)

    private

    def service = SOURCES.fetch(size).first
    def last_fall = result&.last_fall
    def entry = service::ENTRY
  end
end
