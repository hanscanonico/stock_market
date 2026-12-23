# frozen_string_literal: true

module Assets
  # What each stock of a group returned over a finished month, best first, and what each has done since.
  class GroupPerformersService
    include Callable
    include CachedRead

    Result = Data.define(:first_date, :last_date, :session_date, :risen, :median, :benchmarks, :performers)

    def initialize(symbols:, benchmarks:, dates:)
      @symbols = symbols
      @benchmarks = benchmarks
      @dates = dates
    end

    def call
      cache_read("group_period_ranking", fingerprint, @benchmarks, @dates.begin, @dates.end) do
        result if ranking.first_date && ranking.last_date
      end
    end

    private

    def result
      Result.new(first_date: ranking.first_date, last_date: ranking.last_date, session_date: session.date,
                 risen: ranking.risen, median: ranking.median, performers: ranking.performers,
                 benchmarks: @benchmarks.index_with { |symbol| ranking.return_of(symbol) })
    end

    # The funds are synced over an hour after the stocks, so the stocks' own sync says nothing of them.
    def fingerprint = shared_fingerprint(Asset.where(symbol: @symbols + @benchmarks))

    def session = @session ||= GroupSession.new(@symbols)

    def ranking
      @ranking ||= PeriodRanking.new(stocks: session.stocks, session_date: session.date, dates: @dates)
    end
  end
end
