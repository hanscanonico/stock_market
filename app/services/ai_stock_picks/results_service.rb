# frozen_string_literal: true

module AiStockPicks
  # Each AI list bought at the close of the first session after the day its article came out and left alone, beside
  # an S&P 500 fund and a Nasdaq 100 fund over the same sessions, dividends included (ADR 0071).
  class ResultsService
    include Callable
    include CachedUntilStockSync
    include IndexSessions

    # Their stored closes take in dividends, as those of the stocks do.
    INDEX = "SPY"
    NASDAQ = "QQQ"
    # Months after the first close.
    PERIODS = [6, 12, 24].freeze
    # Set before any figure (ADR 0071): a list counts from three months on, with at least 80% of its parts priced.
    MIN_AGE = 3
    MIN_PRICED = 0.8

    # Growths are what 1 became, from the list's first close to +to+, the period's last session.
    Move = Data.define(:to, :stock, :index, :nasdaq) do
      def ahead? = stock > index
      def ahead_of_nasdaq? = stock > nasdaq
    end

    # +growth+ is nil for a stock with no close on the list's first session, stored or in the file.
    Holding = Data.define(:symbol, :weight, :growth)

    # +moves+: { months or :now => Move }, each period over. +beaten_share+: the % of 1,000 random lists of as many
    # S&P 500 members of that day it beat, to now; +random_middle+: what the middle one made, in %.
    Outcome = Data.define(:list, :start, :holdings, :moves, :uncounted, :beaten_share, :random_middle) do
      def priced = holdings.select(&:growth)
      def missing = holdings.reject(&:growth)
      def now = moves[:now]
      def counted? = now.present? && uncounted.nil?
      def counted_from = start&.>>(MIN_AGE)
    end

    Result = Data.define(:newest, :outcomes)

    def call
      return if sessions.empty?

      cache_until_stock_sync("ai_stock_picks", newest, DIGEST, StockPicksRaces::DIGEST, Sp500::DIGEST) do
        Result.new(newest: newest, outcomes: LISTS.map { outcome(it) })
      end
    end

    private

    def newest = sessions.last

    def outcome(list)
      start = session_after(list.published_on)
      unless start
        return Outcome.new(list: list, start: nil, holdings: [], moves: {}, uncounted: :young, beaten_share: nil,
                           random_middle: nil)
      end

      holdings = list.weights.map { |symbol, weight| Holding.new(symbol, weight.to_f, growth(symbol, start, newest)) }
      moves = ends(start).transform_values { move(holdings, start, it) }.compact
      uncounted = uncounted(list, start, holdings)
      draws = draws(list, start, holdings) if moves[:now] && uncounted.nil?
      Outcome.new(list: list, start: start, holdings: holdings, moves: moves, uncounted: uncounted,
                  beaten_share: draws&.beaten_share((moves[:now].stock - 1) * 100), random_middle: draws&.middle)
    end

    def uncounted(list, start, holdings)
      return :young if start >> MIN_AGE > newest

      :few_priced if holdings.select(&:growth).sum { list.share(it.symbol) } < MIN_PRICED
    end

    # The last session of each period over, and the newest one.
    def ends(start)
      periods = PERIODS.filter_map do |months|
        [months, session_on_or_before(start >> months)] if start >> months <= newest
      end
      periods.to_h.merge(now: newest).select { |_, day| day > start }
    end

    def move(holdings, start, day)
      priced = holdings.filter_map { |holding| growth(holding.symbol, start, day)&.then { [holding.weight, it] } }
      return if priced.empty?

      stock = priced.sum { |weight, found| weight * found } / priced.sum(&:first)
      Move.new(to: day, stock: stock, index: growth(INDEX, start, day), nasdaq: growth(NASDAQ, start, day))
    end

    def growth(symbol, start, day)
      return 0.0 if AiStockPicks::WIPED_OUT[symbol]&.<=(day)

      first = start_closes.dig(start, asset_ids[symbol]) || AiStockPicks.close(symbol, start)
      last = paid(symbol, day) || end_close(day, asset_ids[symbol]) || AiStockPicks.close(symbol, day)
      (last.to_d / first).to_f if first && last
    end

    def paid(symbol, day)
      AssetTakeover.closed(symbol, on: day)&.cash_per_share || AiStockPicks.deal_value(symbol, on: day)
    end

    def draws(list, start, holdings)
      changes = members_on(list.published_on).filter_map do |symbol|
        growth(symbol, start, newest)&.then { [symbol, (it - 1) * 100] }
      end
      StockPicksRaces::Draws.of(Zlib.crc32(list.key), changes.to_h, size: holdings.count(&:growth))
    end

    # { session => { asset id => close } }: a stock is priced only with a close on the first session itself.
    def start_closes
      @start_closes ||= Assets::Value.closes_at_each(starts, asset_ids: asset_ids.values, max_age: 0)
    end

    # A stock that stopped trading counts at its last close. Only the random lists, drawn from members, need the newest.
    def end_close(day, id) = (day == newest ? newest_closes : period_closes).dig(day, id)

    def newest_closes = @newest_closes ||= closes_at([newest], asset_ids.values)

    def period_closes
      @period_closes ||= begin
        days = starts.flat_map { |start| ends(start).values }.uniq - [newest]
        closes_at(days, asset_ids.values_at(INDEX, NASDAQ, *AiStockPicks.symbols).compact)
      end
    end

    def closes_at(days, ids) = Assets::Value.closes_at_each(days, asset_ids: ids, max_age: (newest - starts.min).to_i)
    def starts = @starts ||= LISTS.filter_map { session_after(it.published_on) }.uniq
    def members_on(day) = (@members_on ||= {})[day] ||= Sp500.members_on(day)

    def asset_ids
      @asset_ids ||= begin
        members = LISTS.flat_map { members_on(it.published_on) }
        Asset.where(symbol: [INDEX, NASDAQ, *AiStockPicks.symbols, *members].uniq).pluck(:symbol, :id).to_h
      end
    end

    def sessions
      @sessions ||= Assets::Value.where(asset_id: Asset.where(symbol: INDEX).select(:id),
                                        date: LISTS.map(&:published_on).min..).order(:date).pluck(:date)
    end
  end
end
