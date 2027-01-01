# frozen_string_literal: true

module WitchingDays
  # The expiry days of one market, read on its main index.
  class Market
    Day = Data.define(:date, :change, :after, :volume)
    # What the days of one decade have in common, or any session at all.
    Group = Data.define(:decade, :day, :after, :volume)

    attr_reader :key, :index_name, :days

    delegate :last_date, :any_day, :any_after, to: :@moves

    def initialize(key:, index_name:, dates:, moves:, volumes:)
      @key = key
      @index_name = index_name
      @dates = dates
      @moves = moves
      @days = dates.filter_map do |date|
        move = moves.rows[date]
        Day.new(date: date, change: move.day, after: move.after, volume: volumes[date]) if move
      end
    end

    def decades = days.group_by { |day| day.date.year.floor(-1) }.map { |decade, group| summary(group, decade: decade) }
    def all = summary(days)
    def any = Group.new(decade: nil, day: any_day, after: any_after, volume: nil)
    def upcoming = @dates.select { |date| date > last_date }.first(QuarterlyExpiries::MONTHS.size)
    def next_year = upcoming.first&.year

    # Newest first, by year.
    def years_since(year) = days_since(year).reverse.group_by { |day| day.date.year }

    def chart_since(year)
      followed = days_since(year).select(&:after)
      Charts::Columns.new(followed.index_with { |day| [day.after] }) if followed.many?
    end

    private

    def days_since(year) = days.select { |day| day.date.year >= year }

    def summary(group, decade: nil)
      Group.new(decade: decade, day: ChangeSummary.of(group.map(&:change)),
                after: ChangeSummary.of(group.filter_map(&:after)), volume: Median.of(group.filter_map(&:volume)))
    end
  end
end
