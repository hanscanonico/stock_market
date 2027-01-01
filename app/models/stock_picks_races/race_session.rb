# frozen_string_literal: true

module StockPicksRaces
  # The race's newest session: the index's, once most lists have every stock still trading at it. A list with a stock
  # behind runs on that stock's last close without holding the others back (ADR 0060).
  class RaceSession
    include Assets::SessionMonths

    def initialize(lists, index:, today: Date.current)
      @lists = lists
      @index = index
      @closed = AssetTakeover.symbols_closed_by(today)
    end

    def date
      return @date if defined?(@date)

      @date = [dates[@index], quorum].compact.min
    end

    private

    # The session that more than half the lists have reached.
    def quorum
      reached = @lists.filter_map { |list| live(list.symbols).min }.sort.reverse
      reached[reached.size / 2]
    end

    def live(symbols)
      (symbols - @closed).filter_map { dates[it] }.select { it >= newest - Assets::GroupSession::MAX_LAG }
    end

    def newest = @newest ||= dates.values.max

    def dates
      @dates ||= Asset.where(symbol: [@index, *@lists.flat_map(&:symbols)].uniq).where.not(current_price_date: nil)
                      .pluck(:symbol, :current_price_date).to_h
    end
  end
end
