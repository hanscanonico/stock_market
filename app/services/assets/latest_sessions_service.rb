# frozen_string_literal: true

module Assets
  # The last sessions of an asset, each with the last time it moved as much, or closed as high or as low.
  class LatestSessionsService
    include Callable
    include ArticleDataQueries

    KEPT = 10
    # Below a week, "the largest rise since Tuesday" says nothing.
    MIN_SESSIONS_BACK = 5
    # With less history to compare with, almost any day would pass for a record.
    MIN_MONTHS = 12

    # +move_since+ and +close_since+ are nil when too recent, and :ever when nothing in our prices compares.
    Session = Data.define(:date, :close, :change, :move_since, :close_since)
    Result = Data.define(:first_date, :sessions, :run, :record_on, :record_close)

    def initialize(symbol:, from: nil)
      @symbol = symbol
      @from = from
    end

    def call
      asset = find_assets([@symbol]).first
      cached("latest_sessions", [asset], @symbol, @from) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @dates, @closes = closes_since_last_hole(asset, from: @from).transpose
      return if @dates.nil? || @dates.last < @dates.first >> MIN_MONTHS

      Result.new(first_date: @dates.first, sessions: last_indexes.map { |index| session(index) }, run: run,
                 record_on: @dates[@closes.index(@closes.max)], record_close: @closes.max)
    end

    # Newest first. The first close of all has no change.
    def last_indexes = (1...@dates.size).last(KEPT).reverse

    def session(index)
      Session.new(date: @dates[index], close: @closes[index], change: changes[index],
                  move_since: since(changes, index), close_since: since(@closes, index))
    end

    # A rise is compared with higher values, a fall with lower ones.
    def since(values, index)
      direction = changes[index] <=> 0
      return if direction.zero?

      found = (0...index).to_a.rfind { |past| values[past] && (values[past] <=> values[index]) != -direction }
      return :ever unless found

      @dates[found] if index - found >= MIN_SESSIONS_BACK
    end

    def changes
      @changes ||= [nil, *@closes.each_cons(2).map { |before, after| change_percent(before, after) }]
    end

    def run
      directions = changes.compact.reverse.map { |change| change <=> 0 }
      directions.take_while { |direction| direction == directions.first }.size
    end
  end
end
