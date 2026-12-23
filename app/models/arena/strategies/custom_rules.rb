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

      delegate :limit_reached?, :trails?, to: :rulebook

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
        matches = quoted.select { |asset| rulebook.buy.all? { |rule| states[[rule, asset]] == :holds } }
        @verdict = Verdict.new(market: market, on: on, opening: opening,
                               matches: by_strength(matches, market: market, on: on),
                               sell_ids: quoted.select { |asset| sell?(asset, states) }.to_set(&:id),
                               ended_ids: quoted.select { |asset| buy_ended?(asset, states) }.to_set(&:id))
      end

      # The Arena's days include crypto weekends, when a stock sold on Friday would be bought back at Friday's close.
      # A round's first day keeps the last close, which its benchmark starts from too.
      def quoted_on(universe, market:, on:)
        windows = market.windows(universe, on: on, rows: 1)
        universe.select { |asset| windows.fetch(asset).last&.date == on }
      end

      # An answer the data can't give never sells.
      def sell?(asset, states)
        return rulebook.sell.any? { |rule| states[[rule, asset]] == :holds } unless rulebook.sells_by_default?

        buy_ended?(asset, states)
      end

      def buy_ended?(asset, states)
        rulebook.buy.any? { |rule| states[[rule, asset]] == :does_not_hold }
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
