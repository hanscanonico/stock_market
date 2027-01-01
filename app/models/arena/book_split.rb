# frozen_string_literal: true

module Arena
  # A book's test cut at the last close before Book#splits_on, each part against holding the benchmark from the same
  # stake: docs/adr/0066-since-the-book.md.
  class BookSplit
    # Of prices for every fund, before a part before the book says anything.
    BEFORE_YEARS = 5
    # Of closes after it, before a part since the book does.
    SINCE_YEARS = 1

    # Measured from the close of +first_on+, the day before +counted_from+. The mix is the plain mix of the benchmark
    # and cash that fell as much, only beside a part after the book.
    Part = Data.define(:first_on, :counted_from, :last_on, :growth, :annual_return_pct, :held_annual_return_pct,
                       :max_drawdown_pct, :held_max_drawdown_pct, :verdict, :mix_share_pct, :mix_annual_return_pct,
                       :mix_verdict)

    # [[date, what the strategy became in percent of what holding became]] at the end of each month, and on the first
    # and last days. +split_on+ is the last close before the book, nil when its funds came after it.
    Lead = Data.define(:rows, :split_on)

    attr_reader :before, :since, :growth, :lead

    # +equity+ and +benchmark+ as a test stores them, over the same days.
    def initialize(equity:, benchmark:, splits_on:)
      rows = sessions(equity, benchmark)
      cut = rows.rindex { |row| row.first < splits_on }
      @growth = rows.last[1] / rows.first[1]
      @early = cut.to_i.zero?
      @before = part(rows[..cut]) if !@early && (rows.first.first >> (12 * BEFORE_YEARS)) <= splits_on
      @since = since_of(@early ? rows : rows[cut..])
      @lead = lead_of(rows, (rows[cut].first unless @early))
    end

    # Its funds began after the book came out, so there's nothing before it.
    def funds_after_book? = @early

    # Some years before the book, too few to say.
    def too_short? = !@early && @before.nil?

    # Too little time since the book, or none yet.
    def too_recent? = @since.nil?

    private

    def since_of(rows) = (part(rows, mix: true) if (rows.first.first >> (12 * SINCE_YEARS)) <= rows.last.first)

    # Days when only coins trade carry Friday's values, and would cut a part two days short.
    def sessions(equity, benchmark)
      equity.zip(benchmark).filter_map do |(day, value), (_, held)|
        date = Date.iso8601(day.to_s)
        [date, value.to_f, held.to_f] unless date.saturday? || date.sunday?
      end
    end

    def part(rows, mix: false)
      points, held = [1, 2].map { |column| rebased(rows, column) }
      days = (rows.last.first - rows.first.first).to_i
      Part.new(first_on: rows.first.first, counted_from: rows.second.first, last_on: rows.last.first,
               growth: points.last.last / Backtest::STAKE, **yearly(points.last.last, held.last.last, days),
               **falls(points, held, days, mix: mix))
    end

    def rebased(rows, column) = rows.map { |row| [row.first, row[column] * Backtest::STAKE / rows.first[column]] }

    def yearly(value, held_value, days)
      { annual_return_pct: annual(value, days), held_annual_return_pct: annual(held_value, days),
        verdict: LevelWithHolding.compare(value, held_value, days: days) }
    end

    def falls(points, held, days, mix:)
      fall, held_fall = [points, held].map { |series| EquityCurve.max_drawdown_pct(series) }
      plain = SameFall.new(fall_pct: fall, benchmark: held).mix if mix
      verdict = SameFall.verdict(value: points.last.last, held_value: held.last.last, fall_pct: fall,
                                 held_fall_pct: held_fall, mix_value: plain&.final_value, days: days)
      { max_drawdown_pct: fall, held_max_drawdown_pct: held_fall, mix_share_pct: plain&.shown_share_pct,
        mix_annual_return_pct: plain && annual(plain.final_value, days), mix_verdict: verdict }
    end

    # Unrounded, as EquityCurve.annual_return_pct isn't: the page rounds it once, to a tenth.
    def annual(value, days) = (((value / Backtest::STAKE)**(365.25 / days)) - 1) * 100

    def lead_of(rows, split_on)
      ends = rows.each_cons(2).filter_map { |row, following| row if row.first.month != following.first.month }
      first = rows.first
      picked = [first, *ends, rows.last].uniq(&:first)
      Lead.new(rows: picked.map { |day, value, held| [day, value * first[2] / (held * first[1]) * 100] },
               split_on: split_on)
    end
  end
end
