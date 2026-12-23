# frozen_string_literal: true

module ClockChanges
  class IndexPage
    SINCE = 1990
    NEXT_GAPS = 2

    # The hours of one exchange on the clocks of the other city.
    View = Data.define(:city, :other_city)

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def markets
      @markets ||= (@locale == :fr ? [paris, new_york] : [new_york, paris]).compact.select { |market| market.days.any? }
    end

    def last_date = markets.map(&:last_date).max

    def views
      views = [View.new(city: :new_york, other_city: :paris), View.new(city: :paris, other_city: :new_york)]
      @locale == :fr ? views : views.reverse
    end

    def gaps
      @gaps ||= TradingHours.gaps(Date.current.year..(Date.current.year + 1))
                            .select { |gap| gap.end >= Date.current }.first(NEXT_GAPS)
    end

    # Any day when both cities have changed their clocks, or neither.
    def usual_day = gaps.first.end + 1

    private

    def new_york = market("S&P 500", "^GSPC", :new_york)
    def paris = market("CAC 40", "^FCHI", :paris)

    def market(index_name, symbol, city)
      changes = ClockChange.in(city, SINCE..Date.current.year)
      moves = Assets::EventDaysService.call(dates: changes.map(&:date), index: symbol)
      Market.new(index_name: index_name, changes: changes, moves: moves) if moves
    end
  end
end
