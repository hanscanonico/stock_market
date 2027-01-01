# frozen_string_literal: true

module ClockChanges
  # An index on the first session after each clock change of its city.
  class Market
    Day = Data.define(:date, :season, :move)
    Season = Data.define(:name, :changes, :worst, :without_worst)

    attr_reader :index_name, :days

    delegate :last_date, :any_day, to: :@moves

    def initialize(index_name:, changes:, moves:)
      @index_name = index_name
      @moves = moves
      @days = changes.filter_map do |change|
        row = moves.rows[change.date]
        Day.new(date: change.date, season: change.season, move: row.day) if row
      end
    end

    def first_year = days.first.date.year
    def chart = Charts::Columns.new(days.index_with { |day| [day.move] })

    def seasons
      @seasons ||= days.group_by(&:season).sort_by { |name, _| name == :spring ? 0 : 1 }.map do |name, group|
        worst = group.min_by(&:move)
        Season.new(name: name, changes: summary(group), worst: worst, without_worst: summary(group - [worst]))
      end
    end

    # Newest first, with the day of each season.
    def years
      by_year = days.group_by { |day| day.date.year }.sort.reverse.to_h
      by_year.transform_values { |group| group.index_by(&:season) }
    end

    private

    def summary(group) = ChangeSummary.of(group.map(&:move))
  end
end
