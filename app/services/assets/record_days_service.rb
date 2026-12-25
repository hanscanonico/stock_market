# frozen_string_literal: true

module Assets
  # The ten worst and ten best sessions of a stock, each with its market that day and the stock over the month after.
  class RecordDaysService
    include Callable
    include ArticleDataQueries

    KEPT = 10
    # Rounded far below what a close can show, so that an exact 1.25% isn't lost to binary fractions.
    CHANGE = Arel.sql("ROUND(((close / close_before - 1) * 100)::numeric, 9)")
    CHANGE_AFTER = Arel.sql("ROUND(((close_later / close - 1) * 100)::numeric, 9)")

    Day = Data.define(:date, :change, :market_change, :change_after)
    # +worst_day+ and +best_day+ are those of the past 12 months.
    Result = Data.define(:first_date, :last_date, :worst, :best, :worst_day, :best_day)

    # +month+ is a number of sessions.
    def initialize(symbol:, market:, month: 21, from: nil)
      @symbol = symbol
      @market = market
      @month = month
      @from = from
    end

    def call
      assets = find_assets([@symbol, @market])
      cached("record_days", assets, @symbol, @market, @month, @from) { compute(*assets) } if assets.size == 2
    end

    private

    def compute(stock, market)
      # On holidays the source repeats the last price of a stock of Paris, without volume.
      traded = closes(stock).where("volume > 0")
      first, last = traded.pick(Arel.sql("MIN(date)"), Arel.sql("MAX(date)"))
      return unless first

      falls = moves(traded).where("close < close_before").order(CHANGE, :date)
      rises = moves(traded).where("close > close_before").order(CHANGE.desc, :date)
      Result.new(first_date: first, last_date: last, worst: days(falls, market), best: days(rises, market),
                 worst_day: newest(falls, last), best_day: newest(rises, last))
    end

    def closes(asset) = asset.asset_values.where(date: @from..).where("close > 0").reorder(nil)

    # The database reads up to 60 years of closes ten times faster than Ruby.
    def moves(closes)
      bars = closes.select(
        "date", "close::float8 AS close", "LAG(close::float8) OVER (ORDER BY date) AS close_before",
        "LEAD(close::float8, #{@month.to_i}) OVER (ORDER BY date) AS close_later"
      )
      Value.unscoped.from(bars, :asset_values).where.not(close_before: nil)
    end

    def days(ranked, market)
      found = ranked.limit(KEPT).pluck(:date, CHANGE, CHANGE_AFTER)
      market_changes = moves(closes(market)).where(date: found.map(&:first)).pluck(:date, CHANGE).to_h
      found.map do |date, change, change_after|
        Day.new(date: date, change: change, market_change: market_changes[date], change_after: change_after)
      end
    end

    def newest(ranked, last)
      date, change = ranked.where(date: ((last << 12) + 1)..).pick(:date, CHANGE)
      ExtremesService::Move.new(date: date, change: change) if date
    end
  end
end
