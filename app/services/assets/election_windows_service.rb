# frozen_string_literal: true

module Assets
  # How an index moved around two-round elections, held on days without a session.
  class ElectionWindowsService
    include Callable
    include ArticleDataQueries
    include ClosesAhead

    MONTHS_BEFORE = 6
    MONTHS_AFTER = [1, 6, 12].freeze

    Row = Data.define(:year, :before, :first_round, :between, :second_round, :after)
    # +change+ runs from +since+, the last close six months before the first round, to the newest close.
    Upcoming = Data.define(:election, :since, :change)
    Result = Data.define(:last_date, :rows, :upcoming, :after_any_day)

    def initialize(symbol:, elections:)
      @symbol = symbol
      @elections = elections
    end

    def call
      asset = find_assets([@symbol]).first
      cached("election_windows", [asset], @symbol, @elections) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @dates, @closes = contiguous_segments(closes_between(asset, nil, Date.current)).last&.transpose
      return if @dates.nil?

      held, coming = @elections.partition { |election| election.first_round < @dates.last }
      Result.new(last_date: @dates.last, rows: held.filter_map { |election| row(election) },
                 upcoming: coming.first && upcoming(coming.first),
                 after_any_day: MONTHS_AFTER.index_with { |months| after_any_day(months) })
    end

    def row(election)
      start = last_before((election.first_round << MONTHS_BEFORE) + 1)
      return if start.nil?

      first = last_before(election.first_round)
      second = last_before(election.second_round) if election.second_round < @dates.last
      Row.new(year: election.year, before: change(start, first), first_round: change(first, first + 1),
              between: second && change(first, second), second_round: second && change(second, second + 1),
              after: MONTHS_AFTER.index_with { |months| change_after(second, months) if second })
    end

    # Nil until the six months before the first round have begun.
    def upcoming(election)
      since = last_before((election.first_round << MONTHS_BEFORE) + 1)
      return if since.nil? || since == @dates.size - 1

      Upcoming.new(election: election, since: @dates[since], change: change(since, @dates.size - 1))
    end

    def last_before(date)
      index = (@dates.bsearch_index { |session| session >= date } || @dates.size) - 1
      index unless index.negative?
    end

    def after_any_day(months)
      ChangeSummary.of(@dates.each_index.filter_map { |index| change_after(index, months) })
    end
  end
end
