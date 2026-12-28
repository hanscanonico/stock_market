# frozen_string_literal: true

module Assets
  # How an asset did from the close of one day to that of another, and in each calendar year and month between them.
  class PastPerformanceService
    include Callable
    include ArticleDataQueries
    include BelowHighs

    # Fewer daily changes say little about how much a price swings.
    FEWEST_CHANGES = 20
    LONGEST_BY_MONTH = 2.years

    # +back_on+ is the day that the close was at its high again.
    Fall = Data.define(:change, :from, :to, :back_on)
    # +up_to+ is the last close of a year or a month that isn't over.
    Span = Data.define(:first_day, :change, :up_to)
    # +first+, +last+, +highest+ and +lowest+ are [date, close]. A rate changes in points, and only that.
    Result = Data.define(:first, :last, :change, :yearly, :highest, :lowest, :largest_fall, :volatility, :years,
                         :months, :holes)

    def initialize(asset:, from: nil, to: Date.current)
      @asset = asset
      @from = from
      @to = to
    end

    def call
      return if closes.size < 2

      first, last = closes.values_at(0, -1)
      Result.new(first: first, last: last, change: change(first, last), highest: closes.max_by(&:last),
                 lowest: closes.min_by(&:last), years: spans(:year), months: months, holes: holes, **swings)
    end

    private

    # A day alone is measured from the close before it.
    def closes
      @closes ||= begin
        start = first_index
        start -= 1 if start&.positive? && bars.last.first == @from
        start ? bars.drop(start) : []
      end
    end

    # The close of the first day, or the last one before it, or the next one if there is a hole there.
    def first_index
      return 0 if @from.nil?

      bars.rindex { |date, _| date.between?(@from - START_TOLERANCE_DAYS, @from) } ||
        bars.index { |date, _| date > @from }
    end

    # With the end of the year before, which the first year is measured from.
    def bars
      @bars ||= closes_between(@asset, @from && (@from.beginning_of_year - START_TOLERANCE_DAYS), @to)
                .select { |_, close| @asset.rate? || close.positive? }
    end

    def change((_, before), (_, after)) = @asset.rate? ? after - before : change_percent(before, after)

    def swings
      return { yearly: nil, largest_fall: nil, volatility: nil } if @asset.rate?

      { yearly: yearly, largest_fall: largest_fall, volatility: volatility }
    end

    def yearly
      (first, before), (last, after) = closes.values_at(0, -1)
      annualized_percent(after / before, first, last) if last >= first.next_year
    end

    def largest_fall
      change, (from, high), (to,) = deepest_fall(closes)
      return unless change.negative?

      back_on, = closes.find { |date, close| date > to && close >= high }
      Fall.new(change: change, from: from, to: to, back_on: back_on)
    end

    # The standard deviation of the daily log returns, as a yearly rate.
    def volatility
      moves = contiguous_segments(closes).flat_map { |days| days.each_cons(2).map { |(_, a), (_, b)| Math.log(b / a) } }
      return if moves.size < FEWEST_CHANGES

      mean = moves.sum / moves.size
      variance = moves.sum { |move| (move - mean)**2 } / (moves.size - 1)
      Math.sqrt(variance * sessions_per_year) * 100
    end

    # A cryptocurrency has a close every day.
    def sessions_per_year = @asset.category == "crypto" ? 365 : VolatilityService::SESSIONS_PER_YEAR

    def months = closes.last.first <= closes.first.first + LONGEST_BY_MONTH ? spans(:month) : []

    # Those that the period covers from their first session, each measured from the last close before it.
    def spans(unit)
      days = bars.group_by { |date, _| date.public_send(:"beginning_of_#{unit}") }
      days.each_cons(2).filter_map do |(_, before), (first_day, within)|
        next if @from && within.first.first < @from
        next if first_day - before.last.first > START_TOLERANCE_DAYS

        span(first_day, first_day.public_send(:"end_of_#{unit}"), before.last, within.last)
      end
    end

    def span(first_day, last_day, before, after)
      date, = after
      if after == bars.last
        up_to = date unless ExchangeSession.last_close?(date, last_day)
      elsif last_day - date > START_TOLERANCE_DAYS
        return
      end
      Span.new(first_day: first_day, change: change(before, after), up_to: up_to)
    end

    def holes
      closes.each_cons(2).filter_map { |(before, _), (after, _)| [before, after] if after - before > DATA_GAP_DAYS }
    end
  end
end
