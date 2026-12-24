# frozen_string_literal: true

module LiveQuotes
  # The line of a price over five days of trading. Its points are evenly spaced: nights and weekends take no room.
  # The close the source gives for the day before can be another day's, so changes start from the first price.
  class WeekChart < DayChart
    def initialize(quote, week, points: false)
      super(quote)
      @week = week
      @in_points = points
    end

    def period = :week
    def edges = :short_date
    def drawable? = prices.size > FEWEST_POINTS
    def previous_close = first_price
    def change = (@in_points ? price - first_price : ((price / first_price) - 1) * 100).round(2)

    # Where every day but the first begins.
    def day_starts
      days = points.map { |at, _| at_exchange(at).to_date }
      points.each_index.select { |i| i.positive? && days[i] != days[i - 1] }.map { |i| across(points[i].first) }
    end

    private

    def points = @points ||= [*@week.points.select { |at, _| at < @quote.at.to_i }, [@quote.at.to_i, @quote.price]]
    def span = points.first.first..points.last.first
    def across(at) = (places.fetch(at) * WIDTH / (points.size - 1).to_f).round(1)
    def places = @places ||= points.map(&:first).each_with_index.to_h
  end
end
