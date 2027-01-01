# frozen_string_literal: true

module Arena
  module Strategies
    # Trades a user's own rulebook. Held assets keep their place until a sell rule fires, so the ranking only
    # decides which new matches fill the free slots.
    class CustomRules < Base
      RANK_ROWS = 21 # a month of trading days, plus the close it is measured from
      # What the rules say on one day whoever holds what: matches best first, and the ids they would sell.
      Verdict = Data.define(:market, :on, :opening, :matches, :sell_ids, :ended_ids) do
        def for?(market, on, opening) = self.market.equal?(market) && self.on == on && self.opening == opening
      end

      def window_rows
        [rulebook.rows_needed, RANK_ROWS].max
      end

      # Those of the assets traded, whose own rules and ranking read them; the rules of an instrument wait for its own.
      def bars_needed = [rulebook.rows_needed(rulebook.rules_reading(nil)), RANK_ROWS].max
      def watched_bars_needed(symbol) = rulebook.rows_needed(rulebook.rules_reading(symbol))

      def bar_columns
        %i[close volume open high low]
      end

      # A slot without a match stays in cash.
      def cash_parts(free_slots:, **)
        free_slots
      end

      def rank(universe, market:, on:, held_ids:, opening: false)
        verdict = verdict_on(universe, market: market, on: on, opening: opening)
        kept = universe.select { |asset| held_ids.include?(asset.id) && verdict.sell_ids.exclude?(asset.id) }
        kept + verdict.matches.reject { |asset| held_ids.include?(asset.id) }
      end

      def choosable(assets, market:, on:)
        states = market.signals(assets, rulebook.buy, on: on)
        assets.select { |asset| rulebook.tells_buy? { |rule| states[[rule, asset]] } }
      end

      delegate :limit_reached?, :trails?, :watched_symbols, to: :rulebook

      # Until a buy rule stops holding on a day it has a price, or they would buy it back the day after the sale.
      def resting_ids(asset_ids, universe, market:, on:)
        return [] if asset_ids.empty?

        asset_ids - verdict_on(universe, market: market, on: on, opening: false).ended_ids.to_a
      end

      private

      def rulebook
        @rulebook ||= Rulebook.build(@config)
      end

      # Kept for the day: a backtest's later starts ask again about the same one.
      def verdict_on(universe, market:, on:, opening:)
        return @verdict if @verdict&.for?(market, on, opening)

        quoted = opening ? universe : quoted_on(universe, market: market, on: on)
        states = market.signals(quoted, rulebook.rules, on: on)
        matches = quoted.select { |asset| rulebook.buys? { |rule| states[[rule, asset]] } }
        sold = quoted.select { |asset| rulebook.sells? { |rule| states[[rule, asset]] } }
        ended = quoted.select { |asset| rulebook.buy_ended? { |rule| states[[rule, asset]] } }
        @verdict = Verdict.new(market: market, on: on, opening: opening,
                               matches: by_strength(matches, market: market, on: on),
                               sell_ids: sold.to_set(&:id), ended_ids: ended.to_set(&:id))
      end

      # The Arena's days include crypto weekends, when a stock sold on Friday would be bought back at Friday's close.
      # A round's first day keeps the last close, which its benchmark starts from too.
      def quoted_on(universe, market:, on:)
        windows = market.windows(universe, on: on, rows: 1)
        universe.select { |asset| windows.fetch(asset).last&.date == on }
      end

      def by_strength(assets, market:, on:)
        return assets if assets.size < 2

        windows = market.windows(assets, on: on, rows: RANK_ROWS)
        direction = rulebook.rank_by == "weakest" ? 1 : -1
        assets.sort_by { |asset| [direction * change(windows.fetch(asset)), asset.id] }
      end

      def change(bars)
        first = bars.first.close
        first.zero? ? 0 : (bars.last.close - first) / first
      end
    end
  end
end
