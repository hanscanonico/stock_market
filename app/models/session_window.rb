# frozen_string_literal: true

# Sessions in a row across the end of a month, known in advance from the calendar of an exchange.
class SessionWindow
  EXCHANGES = { "^GSPC" => NewYorkSession, "^FCHI" => ParisSession }.freeze
  # The year-end rally runs over the last of December and the first of January.
  RALLY = { before: 5, after: 2 }.freeze
  MONTH_TURN = { before: 1, after: 3 }.freeze

  attr_reader :day_before, :first_day, :last_day

  class << self
    # Those of the winter of a day of December or January.
    def year_end_rally(symbol, day) = across_new_year(symbol, day, **RALLY)
    def start_of_year(symbol, day, sessions:) = across_new_year(symbol, day, before: 0, after: sessions)

    # That under way at the close of +day+, or else the next one.
    def month_turn(symbol, day)
      turns = [day << 1, day].filter_map { |month| across(symbol, month, **MONTH_TURN) }
      turns.find { |turn| day < turn.last_day }
    end

    private

    def across_new_year(symbol, day, **)
      return unless [12, 1].include?(day.month)

      across(symbol, Date.new(day.month == 1 ? day.year - 1 : day.year, 12), **)
    end

    # The last sessions of +month+ and the first of the next one. Nil past the known calendar.
    def across(symbol, month, before:, after:)
      exchange = EXCHANGES[symbol]
      return unless exchange

      ending, starting = [month, month.next_month].map { |date| exchange.trading_days(date.all_month) }
      new([*ending.last(before + 1), *starting.first(after)]) if starting.size >= after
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
