# frozen_string_literal: true

module HalfYears
  Index = Data.define(:key, :name, :symbol, :currency, :result) do
    delegate :last_date, to: :result

    def so_far(live) = LiveQuotes::PeriodSoFar.newest_of(latest, live)
    def unfinished? = !result.halves.all?(&:complete)

    def summers = side(:may_to_october)
    def winters = side(:november_to_april)
    def started = complete.first.last_month << 6
    def ended = complete.last.last_month
    def grown_all_year(amount) = amount * complete.last.close / complete.first.before

    # What +amount+ became by the end of each half: from November to April only, from May to October only, and all year.
    def chart(amount)
      grown = Assets::CalendarMonthsService::HALVES.values.index_with(1.0)
      rows = complete.map do |half|
        grown[half.last_month.month] *= 1 + (half.change / 100)
        [half.last_month.end_of_month, [*grown.values, grown.values.inject(:*)].map { it * amount }]
      end
      Charts::Growth.new([[started.end_of_month, [amount] * 3], *rows])
    end

    # Newest first, by the year of the summer; the winter is the one that follows it.
    def years
      by_year = result.halves.group_by { |half| (half.last_month << 6).year }
      by_year.sort.reverse.map { |year, halves| [year, *halves_by_month(halves).values_at(10, 4)] }
    end

    private

    # The half of the last close.
    def latest
      last_month = last_month_of(last_date)
      half = result.halves.find { |candidate| candidate.last_month == last_month }
      return unless half

      PeriodUnderWay.new(first_day: last_month << 5, last_day: last_month.end_of_month, change: half.change,
                         as_of: last_date)
    end

    def last_month_of(date) = Assets::HalfYearsService.last_month_of_half(date)
    def complete = result.halves.select(&:complete)
    def halves_by_month(halves) = halves.index_by { |half| half.last_month.month }

    def side(key)
      month = Assets::CalendarMonthsService::HALVES.fetch(key)
      Side.new(key: key, changes: complete.select { |half| half.last_month.month == month }.map(&:change))
    end
  end
end
