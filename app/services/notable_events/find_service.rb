# frozen_string_literal: true

module NotableEvents
  # The events of the list that happened on or after +since+, read from the pages that cover them, as attributes of
  # a NotableEvent.
  class FindService
    include Callable

    RECORD_WAIT_MONTHS = 3
    STREAK = 7
    ARENA_HORIZONS = %w[month two_months year].freeze

    def initialize(since:)
      @since = since
    end

    def call
      [*crosses, *falls(Corrections::IndexPage, "correction", &:corrections),
       *falls(BearMarkets::IndexPage, "bear_market", &:bear_markets), *records, *extreme_days, *streaks,
       *arena_rounds, *period_ends]
    end

    private

    def crosses
      AverageCrosses::IndexPage.build(locale: :en).indexes.flat_map do |index|
        since_first(index.result.crosses, &:date).map do |cross, earlier|
          previous = earlier.rfind { it.golden == cross.golden }
          event("cross", index.symbol, cross.golden ? "golden" : "death", cross.date, previous_on: previous&.date)
        end
      end
    end

    def falls(page, kind)
      page.build(locale: :en).indexes.flat_map do |index|
        since_first(yield(index.result), &:entered_on).map do |fall, earlier|
          event(kind, index.symbol, "entered", fall.entered_on, high_on: fall.high_on,
                                                                previous_on: earlier.last&.entered_on)
        end
      end
    end

    def records
      RecordHighs::IndexPage.build(locale: :en).indexes.flat_map do |index|
        index.result.record_dates.each_cons(2).filter_map do |before, date|
          next if date < @since || before > date << RECORD_WAIT_MONTHS

          event("record", index.symbol, "close", date, previous_on: before)
        end
      end
    end

    # The best and the worst day of the last 12 months, as the page shows them.
    def extreme_days
      Extremes::IndexPage.build(locale: :en).indexes.flat_map do |index|
        { "best" => index.best_day, "worst" => index.worst_day }.filter_map do |side, move|
          next if move.nil? || move.date < @since

          event("extreme_day", index.symbol, side, move.date,
                change: move.change, rank: index.periods[:day].public_send(side).index(move)&.succ)
        end
      end
    end

    # The day the run under way reached STREAK closes.
    def streaks
      Streaks::IndexPage.build(locale: :en).indexes.filter_map do |index|
        unit = index.units.fetch(:day)
        run = unit.current
        next if run.nil? || run.length < STREAK

        date = session_before(index.symbol, run.last_date, run.length - STREAK)
        next if date.nil? || date < @since

        previous = unit.before(run.with(length: STREAK))
        event("streak", index.symbol, run.rising? ? "rises" : "falls", date, previous_on: previous&.last_date)
      end
    end

    def session_before(symbol, date, sessions)
      Assets::Value.joins(:asset).where(assets: { symbol: symbol }, date: ..date).order(date: :desc)
                   .offset(sessions).pick(:date)
    end

    def arena_rounds
      ARENA_HORIZONS.flat_map do |horizon|
        Arena::FinishedRound.recent(horizon, limit: 2).flat_map { |round| claude_places(round) }
      end
    end

    def claude_places(round)
      return [] if round.provisional? || round.ends_on < @since || round.entries.size < 2

      { "first" => round.entries.first, "last" => round.entries.last }.filter_map do |place, entry|
        next unless Arena::StrategyRegistry.claude_keys.include?(entry.agent.strategy_key)

        event("arena_round", "#{round.horizon}:#{round.ends_on}", place, round.ends_on,
              horizon: round.horizon, strategy_key: entry.agent.strategy_key, return_pct: entry.return_pct.to_f,
              benchmark_return_pct: round.benchmark_return_pct.to_f, agents: round.entries.size)
      end
    end

    # The last session of each finished month, with the figures that its page opens on.
    def period_ends
      last = Assets::UsSession.new.last_finished_month or return []

      (@since.beginning_of_month..last).select { it.day == 1 }.filter_map do |month|
        date = NewYorkSession.last_trading_day(month.end_of_month)
        next if date < @since

        page = Markets::PeriodPage.at(month.year, NotableEvents::Period.part(month))
        next unless page.headlines && headlines_final?(page, month.end_of_month, date)

        event("period_end", month.strftime("%Y-%m"), NotableEvents::Period.variant(month), date, **page.headlines)
      end
    end

    # Each figure is measured to the period's last day: the last session, or the month's last day for a coin. Or
    # else to its last close in the period, once one after it is in, as after a day its market was closed.
    def headlines_final?(page, last_day, last_session)
      rows = page.groups.flat_map(&:rows).index_by(&:symbol)
      Asset.where(symbol: Markets::PeriodPage::HEADLINES.values).all? do |asset|
        row = rows[asset.symbol]
        next false unless row

        row.last_date >= (asset.category == "crypto" ? last_day : last_session) ||
          asset.current_price_date&.after?(last_day)
      end
    end

    # Each item from the first on or after @since, with those before it.
    def since_first(items, &)
      items.each_with_index.filter_map { |item, position| [item, items.first(position)] if yield(item) >= @since }
    end

    def event(kind, subject, variant, occurred_on, **facts)
      { kind: kind, subject: subject, variant: variant, occurred_on: occurred_on, facts: facts.compact }
    end
  end
end
