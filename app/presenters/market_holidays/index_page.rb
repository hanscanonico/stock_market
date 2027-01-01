# frozen_string_literal: true

module MarketHolidays
  # Whether the exchanges trade now, their closing days and short days, and what the S&P 500 did around the past ones.
  class IndexPage
    EXCHANGES = CurrentMarkets::IndexPage::EXCHANGES
    # Short days are the eves of July 4, Christmas and New Year's Day, or the Friday after Thanksgiving.
    SHORT_DAYS = { [7, 3] => :independence_eve, [12, 24] => :christmas_eve, [12, 31] => :new_years_eve }.freeze
    FEWEST_CASES = MarketEvents::AnswerService::FEWEST_CASES

    # +name+: a holiday of the exchange, or the kind of a short day, which +closes_at+.
    Day = Data.define(:date, :name, :closes_at) do
      def short? = !closes_at.nil?
      def anchor = name.to_s.dasherize
    end
    Calendar = Data.define(:exchange, :year, :days) do
      def city = exchange::CITY
      # New York's days go by their name and year, as in #martin-luther-king-2027; Paris's begin with its name.
      def anchor(day) = [(city unless city == :new_york), day.anchor, year].compact.join("-")
    end
    # One EventOutcome for each column: the session before since the first year and since the split, and the one after.
    Row = Data.define(:holiday, :before, :late_before, :after) do
      def cells = [before, late_before, after]
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    def exchanges = EXCHANGES.fetch(@locale)
    def sessions = @sessions ||= exchanges.filter_map(&:current_or_next)

    # When the top line stops being true: the next opening or close of the exchanges it names.
    def changes_at = sessions.map { it.open? ? it.closes_at : it.opens_at }.min

    # This year and the next, as far as New York has published.
    def years
      this_year = today(NewYorkSession).year
      (this_year..(this_year + 1)).select { it <= NewYorkSession::LAST_KNOWN_DAY.year }
    end

    def calendars
      @calendars ||= exchanges.flat_map do |exchange|
        years.select { it <= exchange::LAST_KNOWN_DAY.year }.map { Calendar.new(exchange, it, days(exchange, it)) }
      end
    end

    # Years New York has published and this exchange not yet.
    def unpublished(exchange) = years.select { it > exchange::LAST_KNOWN_DAY.year }

    # The first day of the exchange's calendars from today on, which the page sets apart.
    def next_day(exchange)
      calendars.select { it.exchange == exchange }.flat_map(&:days).find do |day|
        day.date > today(exchange) || (day.date == today(exchange) && !(day.short? && day.closes_at <= Time.current))
      end
    end

    def around = @around ||= AroundService.call
    delegate :chance, to: :around
    def last_date = around&.as_of
    def first_year = around.first_date.year
    def split_year = AroundService::SPLIT_YEAR

    def rows = NewYorkHolidayRules::HOLIDAYS.map { row(it) }.reject { it.before.total.zero? }

    def total = row(nil)
    def any = [around.any[:all], around.any[:late], around.any[:all]]
    def counted?(row) = row.before.total >= FEWEST_CASES
    def first_case(holiday) = around.cases_in(:all, holiday).first.date

    def early = around.outcome(:early, :before)
    def late = @late ||= around.outcome(:late, :before)
    def late_any = around.any[:late]

    private

    def today(exchange) = Time.current.in_time_zone(exchange.zone).to_date

    def row(holiday)
      Row.new(holiday, around.outcome(:all, :before, holiday), around.outcome(:late, :before, holiday),
              around.outcome(:all, :after, holiday))
    end

    def days(exchange, year)
      closed = exchange::HOLIDAYS.select { |date, _| date.year == year }.map { |date, name| Day.new(date, name, nil) }
      short = exchange::EARLY_CLOSES.select { it.year == year }.map do |date|
        Day.new(date, SHORT_DAYS.fetch([date.month, date.day], :day_after_thanksgiving), exchange.new(date).closes_at)
      end
      (closed + short).sort_by(&:date)
    end
  end
end
