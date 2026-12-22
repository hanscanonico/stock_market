# frozen_string_literal: true

module NextYears
  class Year
    # The lowest change of each kind of year, in %.
    KINDS = { strong: 20, good: 10, small: 0, weak: -10, bad: -Float::INFINITY }.freeze
    # Longer runs are too rare to stand alone.
    RUNS = -3..5

    attr_reader :following

    delegate :year, :change, :ytd, to: :@row

    # Each year knows its neighbours, unless one is missing from the history.
    def self.chain(rows)
      by_year = rows.index_by(&:year)
      rows.reduce([]) do |years, row|
        previous = years.last if years.last&.year == row.year - 1
        [*years, new(row, previous: previous, following: by_year[row.year + 1])]
      end
    end

    def initialize(row, previous:, following:)
      @row = row
      @previous = previous
      @following = following
    end

    def kind = KINDS.find { |_kind, lowest| change >= lowest }.first
    def finished? = following.present? && !following.ytd

    # Gains in a row up to this year, or falls when negative. Nil when the run may have begun before our first year.
    def run
      return if @previous.nil?
      return direction if @previous.direction != direction

      @previous.run && (@previous.run + direction)
    end

    def run_group = run&.clamp(RUNS)

    protected

    def direction = change <=> 0
  end
end
