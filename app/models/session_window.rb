# frozen_string_literal: true

# Sessions in a row around New Year, known in advance from the calendar of an exchange.
class SessionWindow
  EXCHANGES = { "^GSPC" => NewYorkSession, "^FCHI" => ParisSession }.freeze
  # The year-end rally runs over the last of December and the first of January.
  RALLY = { december: 5, january: 2 }.freeze

  attr_reader :day_before, :first_day, :last_day

  class << self
    def year_end_rally(symbol, day) = around_new_year(symbol, day, **RALLY)
    def start_of_year(symbol, day, sessions:) = around_new_year(symbol, day, december: 0, january: sessions)

    private

    # That of the winter of a day of December or January. Nil past the known calendar.
    def around_new_year(symbol, day, december:, january:)
      exchange = EXCHANGES[symbol]
      return unless exchange && [12, 1].include?(day.month)

      eve = Date.new(day.month == 1 ? day.year - 1 : day.year, 12)
      decembers, januaries = [eve, eve >> 1].map { |month| exchange.trading_days(month.all_month) }
      new([*decembers.last(december + 1), *januaries.first(january)]) if januaries.any?
    end
  end

  # The change of the window counts from the close of the first of these days, the last one before it.
  def initialize(days)
    @day_before, @first_day = days
    @last_day = days.last
  end

  # From the eve of its first session to the eve of its last one. +bars+ are daily [date, close].
  def under_way(bars)
    date, close = bars.last
    before = bars.assoc(day_before)&.last
    return unless before && date >= day_before && date < last_day

    PeriodUnderWay.new(first_day: first_day, last_day: last_day, change: ((close / before) - 1) * 100, as_of: date)
  end
end
