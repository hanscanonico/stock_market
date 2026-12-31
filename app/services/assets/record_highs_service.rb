# frozen_string_literal: true

module Assets
  # The closes above every earlier one, and where the index stood some months later, next to any other day.
  class RecordHighsService
    include Callable
    include ArticleDataQueries
    include ClosesAhead

    MONTHS_AFTER = [6, 12, 36, 60].freeze
    # The first prices only set the level to beat: until then any rise would pass for a record.
    LEAST_BASE_MONTHS = 9

    Horizon = Data.define(:after_record, :after_any_day)
    Result = Data.define(:counted_from, :last_date, :record_on, :record_close, :total, :sessions, :by_year,
                         :longest_wait, :horizons, :record_dates)

    def initialize(symbol:)
      @symbol = symbol
    end

    def call
      asset = find_assets([@symbol]).first
      cached("records_in_whole_years", [asset], @symbol) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @dates, @closes = closes_since_last_hole(asset).transpose
      records = @dates ? record_indexes : []
      return if records.empty?

      Result.new(counted_from: @dates[counted_days.begin], last_date: @dates.last,
                 record_on: @dates[records.last], record_close: @closes[records.last], total: records.size,
                 sessions: counted_days.size, by_year: records.map { |index| @dates[index].year }.tally,
                 longest_wait: longest_wait(records),
                 horizons: MONTHS_AFTER.index_with { |months| horizon(records, months) },
                 record_dates: @dates.values_at(*records))
    end

    def counted_days
      @counted_days ||= begin
        # A year counted in part would seem to have fewer records than it had.
        start = (@dates.first >> LEAST_BASE_MONTHS).next_year.beginning_of_year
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
      ChangeSummary.of(days.filter_map { |index| change_after(index, months) })
    end
  end
end
