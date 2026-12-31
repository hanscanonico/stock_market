# frozen_string_literal: true

module NextYears
  class Index
    attr_reader :key, :name, :symbol

    def initialize(key:, name:, symbol:, result:)
      @key = key
      @name = name
      @symbol = symbol
      @result = result
    end

    def last_date = @result.as_of
    def years = @years ||= Year.chain(@result&.rows.to_a)
    def finished = @finished ||= years.select(&:finished?)
    def best_to_worst = years.sort_by { |year| -year.change }

    # What the next year did, with the year itself marked across it.
    def chart
      ranked = best_to_worst & finished
      Charts::Columns.new(ranked.to_h { [it.year, [it.following.change, it.change]] }) if ranked.many?
    end

    def any_year = Group.new(key: :any, years: finished)
    def kinds = groups(Year::KINDS.keys, &:kind)
    def gains = groups(1..Year::RUNS.max, &:run_group)
    def falls = groups((Year::RUNS.min..-1).to_a.reverse, &:run_group)
    def kinds_and_any_year = [*kinds, any_year]
    def runs = [*gains, *falls]

    # The year whose next one a reader wonders about: the one under way in December, or else the last full year.
    def watched
      @watched ||= nearly_over? ? years.last : years.reject(&:ytd).last
    end

    def current = years.find(&:ytd)
    def like_watched = kinds.find { |group| group.key == watched.kind }
    def run_like_watched = runs.find { |group| group.key == watched.run_group }

    private

    def nearly_over? = last_date.month == 12 && last_date > Date.current.prev_month

    def groups(keys, &)
      by_key = finished.group_by(&)
      keys.filter_map { |key| Group.new(key: key, years: by_key[key]) if by_key.key?(key) }
    end
  end
end
