# frozen_string_literal: true

module Assets
  # The closes above every earlier one, and where the index stood some months later, next to any other day.
  class RecordHighsService
    include Callable
    include ArticleDataQueries
    include ClosesAhead

    MONTHS_AFTER = [6, 12, 36, 60].freeze
    # The first year of prices only sets the level to beat: until then any rise would pass for a record.
    BASE_MONTHS = 12

    Outcome = Data.define(:total, :rise_share, :average)
    Horizon = Data.define(:after_record, :after_any_day)
    Result = Data.define(:counted_from, :last_date, :last_close, :record_on, :record_close, :total, :sessions, :by_year,
                         :longest_wait, :horizons)

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("record_highs", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @dates, @closes = contiguous_segments(closes_between(asset, nil, Date.current)).last&.transpose
      records = @dates ? record_indexes : []
      return if records.empty?

      Result.new(counted_from: @dates[counted_days.begin], last_date: @dates.last, last_close: @closes.last,
                 record_on: @dates[records.last], record_close: @closes[records.last], total: records.size,
                 sessions: counted_days.size, by_year: records.map { |index| @dates[index].year }.tally,
                 longest_wait: longest_wait(records),
                 horizons: MONTHS_AFTER.index_with { |months| horizon(records, months) })
    end

    def counted_days
      @counted_days ||= begin
        start = @dates.first >> BASE_MONTHS
        (@dates.bsearch_index { |date| date >= start } || @dates.size)...@dates.size
      end
    end

    def record_indexes
      highest = @closes.first(counted_days.begin).max
      counted_days.select do |index|
        record = @closes[index] > highest
        highest = @closes[index] if record
        record
      end
    end

    def longest_wait(records)
      records.each_cons(2).map { |from, to| [@dates[from], @dates[to]] }.max_by { |from, to| to - from }
    end

    def horizon(records, months)
      Horizon.new(after_record: outcome(records, months), after_any_day: outcome(counted_days, months))
    end

    def outcome(days, months)
      changes = days.filter_map { |index| change_after(index, months) }
      return Outcome.new(total: 0, rise_share: nil, average: nil) if changes.empty?

      Outcome.new(total: changes.size, rise_share: changes.count(&:positive?) * 100.0 / changes.size,
                  average: changes.sum / changes.size)
    end
  end
end
