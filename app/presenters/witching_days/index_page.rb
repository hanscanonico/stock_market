# frozen_string_literal: true

module WitchingDays
  class IndexPage
    NEW_YORK_SINCE = 1990
    # The first full year with volumes, which show the expiries. We found no source for the days used in the 1990s.
    PARIS_SINCE = 2005
    LISTED_SINCE = 2015

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def markets
      @markets ||= (@locale == :fr ? [paris, new_york] : [new_york, paris]).compact.select { |market| market.days.any? }
    end

    def last_date = markets.map(&:last_date).max

    # The year of the next expiry, which people add to their search.
    def year = markets.first&.next_year || Date.current.year

    private

    def new_york = market("new_york", "S&P 500", "^GSPC", since: NEW_YORK_SINCE, juneteenth: true)
    def paris = market("paris", "CAC 40", "^FCHI", since: PARIS_SINCE, juneteenth: false)

    def market(key, index_name, symbol, since:, juneteenth:)
      dates = QuarterlyExpiries.dates(since..(Date.current.year + 1), juneteenth: juneteenth)
      moves = Assets::EventDaysService.call(dates: dates, index: symbol)
      return if moves.nil?

      Market.new(key: key, index_name: index_name, dates: dates, moves: moves,
                 volumes: Assets::DayVolumesService.call(symbol: symbol, dates: dates))
    end
  end
end
