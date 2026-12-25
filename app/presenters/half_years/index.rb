# frozen_string_literal: true

module HalfYears
  Index = Data.define(:key, :name, :symbol, :currency, :result) do
    delegate :last_date, to: :result

    def current = result.halves.reject(&:complete).last

    def so_far(live)
      return unless current

      last_day = current.last_month.end_of_month
      LiveQuotes::PeriodSoFar.new(change: current.change, as_of: last_date, last_day: last_day, live: live)
    end

    def summers = side(:may_to_october)
    def winters = side(:november_to_april)
    def started = complete.first.last_month << 6
    def ended = complete.last.last_month
    def grown_all_year(amount) = amount * complete.last.close / complete.first.before

    # Newest first, by the year of the summer; the winter is the one that follows it.
    def years
      by_year = result.halves.group_by { |half| (half.last_month << 6).year }
      by_year.sort.reverse.map { |year, halves| [year, *halves_by_month(halves).values_at(10, 4)] }
    end

    private

    def complete = result.halves.select(&:complete)
    def halves_by_month(halves) = halves.index_by { |half| half.last_month.month }

    def side(key)
      month = Assets::CalendarMonthsService::HALVES.fetch(key)
      Side.new(key: key, changes: complete.select { |half| half.last_month.month == month }.map(&:change))
    end
  end
end
