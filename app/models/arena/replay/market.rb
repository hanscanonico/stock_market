# frozen_string_literal: true

module Arena
  module Replay
    # Arena::StoredMarket's in-memory twin. Loads bars a chunk at a time and keeps only the trailing window, so a
    # 24-year replay holds about two years of bars; days must be visited in order.
    class Market
      Bar = Struct.new(:asset_id, :date, :close, :volume, :open, :high, :low)
      KEEP_ROWS = RecentWindowService::DEFAULT_ROWS
      CHUNK_DAYS = 366

      HISTORY_SQL = <<~SQL.squish
        (SELECT recent.* FROM unnest(ARRAY[:asset_ids]::bigint[]) AS wanted(asset_id)
         CROSS JOIN LATERAL (
           SELECT asset_id, date, close, volume, open, high, low FROM asset_values
           WHERE asset_values.asset_id = wanted.asset_id AND asset_values.date < :starts_on
           ORDER BY asset_values.date DESC LIMIT :rows
         ) recent) AS asset_values
      SQL

      # One asset's kept bars, oldest first; the first +visible+ are dated on or before the day being replayed.
      class Series
        attr_reader :visible

        def initialize
          @bars = []
          @visible = 0
          forget_sides
        end

        def append(bars)
          forget_sides
          @bars.concat(bars)
        end

        def seek(on)
          @visible += 1 while @visible < @bars.size && @bars[@visible].date <= on
        end

        def trim(keep)
          drop = @visible - keep
          return unless drop.positive?

          forget_sides
          @bars = @bars.drop(drop)
          @visible -= drop
        end

        def since(date) = @bars[(@bars.bsearch_index { |bar| bar.date >= date } || @visible)...@visible]
        def window(rows) = @bars[[@visible - rows, 0].max...@visible]
        def last = @visible.zero? ? nil : @bars[@visible - 1]
        def prior = @visible < 2 ? nil : @bars[@visible - 2]
        def before_prior = @visible < 3 ? nil : @bars[@visible - 3]

        # Each side is computed once over the loaded chunk: no indicator reads a later bar
        # (spec/models/arena/rule_spec.rb), so the value on a day is the one that day would have seen.
        def state(condition) = state_at(condition, @visible)

        # The state on its last bar dated on or before +through+, with that bar's date.
        def state_through(condition, through)
          seen = @visible
          seen -= 1 while seen.positive? && @bars[seen - 1].date > through
          seen.zero? ? [:cant_tell, nil] : [state_at(condition, seen), @bars[seen - 1].date]
        end

        private

        def forget_sides
          @sides = {}
          @float_bars = nil
        end

        def sides_of(condition)
          compare = Indicators::IndicatorSpec.compare(condition)
          [series_of(Indicators::IndicatorSpec.left(condition)),
           compare ? series_of(compare) : Array.new(@bars.size, condition.threshold.to_f)]
        end

        # Floats, as decimals make a 200-day average over a chunk ten times slower.
        def series_of(spec)
          @float_bars ||= @bars.map do |bar|
            Bar.new(bar.asset_id, bar.date, *[bar.close, bar.volume, bar.open, bar.high, bar.low].map(&:to_f))
          end
          spec.series(@float_bars)
        end

        def state_at(condition, seen)
          left, right = (@sides[condition] ||= sides_of(condition))
          condition.state_for(at(left, seen), at(right, seen))
        end

        def at(series, seen) = [(series[seen - 2] if seen > 1), (series[seen - 1] if seen.positive?)]
      end

      attr_reader :trading_days

      # A day on which any asset has a bar: every such day is visited, whatever the agent trades.
      def self.trading_days(dates) = Assets::Value.where(date: dates).distinct.order(:date)

      def initialize(agent:, starts_on:, ends_on:)
        @keep_rows = [KEEP_ROWS, agent.strategy.window_rows].max
        @columns = [:asset_id, :date, *agent.strategy.bar_columns]
        @candidates = UniverseService.candidates(agent).to_a
        @watched = Asset.where(symbol: agent.strategy.watched_symbols).index_by(&:symbol)
        @series = [*@candidates, *@watched.values].to_h { |asset| [asset.id, Series.new] }
        @ends_on = ends_on
        @peaks = {}.compare_by_identity
        @trading_days = self.class.trading_days(starts_on..ends_on).pluck(:date)
        @fx = FxRates.new(@candidates.map(&:currency_or_usd).uniq, ends_on: ends_on)
        append(history_before(starts_on))
        @loaded_through = starts_on - 1
      end

      def universe(_agent, on:)
        seek(on)
        @universe ||= @candidates.select do |asset|
          series = @series[asset.id]
          UniverseService.tradeable?(asset, bars_on_or_before: series.visible, last_date: series.last&.date, as_of: on)
        end
      end

      def windows(assets, on:, rows:)
        raise ArgumentError, "a #{rows}-row window exceeds the #{@keep_rows} rows kept" if rows > @keep_rows

        seek(on)
        assets.index_with { |asset| @series[asset.id].window(rows) }
      end

      # Arena::StoredMarket#signals over the bars in memory.
      def signals(assets, conditions, on:)
        seek(on)
        watched, own = conditions.partition(&:watched?)
        answers = own.product(assets).index_with { |condition, asset| @series[asset.id].state(condition) }
        watched.each { |condition| answers.merge!(watched_signals(assets, condition, on: on)) }
        answers
      end

      # Kept for the day: every pass of a replay asks for the same ones, to trade and then to value what it holds.
      def quotes(assets, on:)
        seek(on)
        missing = assets.reject { |asset| @quotes.key?(asset.id) }
        @quotes.merge!(Quotes.new(market: self, on: on).for(missing)) if missing.any?
        @quotes.slice(*assets.map(&:id))
      end

      def execution_prices(asset_ids, on:)
        seek(on)
        asset_ids.uniq.each_with_object({}) do |id, prices|
          series = @series[id]
          next if series&.last.nil?

          prices[id] = ExecutionPricesService::PricePoint.new(close: series.last.close, date: series.last.date,
                                                              volume: series.last.volume,
                                                              prev_close: series.prior&.close,
                                                              prev_date: series.prior&.date,
                                                              prev_volume: series.prior&.volume,
                                                              prev_prev_close: series.before_prior&.close)
        end
      end

      # Carried from day to day, as the bars kept may no longer reach back to the purchase.
      def peaks(positions, on:)
        seek(on)
        positions.index_with do |position|
          peak = @peaks[position] || Peak.at_purchase(position)
          @peaks[position] = peak.raised_by(@series[position.asset_id].since(peak.on), position.asset)
        end.transform_values(&:close)
      end

      def usd_rates(currencies, on:)
        @fx.rates(currencies, on: on)
      end

      private

      def watched_signals(assets, condition, on:)
        watched = @watched[condition.watch]
        closed_on = ->(traded) { traded.map(&:id).select { @series[it].last&.date == on } }
        WatchedClose.signals(assets, condition, watched: watched, on: on, closed_on: closed_on) do |through|
          @series[watched.id].state_through(condition, through)
        end
      end

      def seek(on)
        return if on == @on
        raise ArgumentError, "a replay visits days in order (#{on} after #{@on})" if @on && on < @on

        load_through(on) if on > @loaded_through
        @universe = nil
        @quotes = {}
        @series.each_value { |series| series.seek(on) }
        @on = on
      end

      def load_through(on)
        @series.each_value { |series| series.trim(@keep_rows) }
        to = (@loaded_through + CHUNK_DAYS).clamp(on, @ends_on)
        append(uncached_rows(Assets::Value.where(asset_id: @series.keys, date: (@loaded_through + 1)..to)))
        @loaded_through = to
      end

      def history_before(starts_on)
        from = ActiveRecord::Base.sanitize_sql(
          [HISTORY_SQL, { asset_ids: @series.keys, starts_on: starts_on, rows: @keep_rows }]
        )
        uncached_rows(Assets::Value.unscoped.from(Arel.sql(from)))
      end

      # A job runs under the query cache, which would hold every chunk for the whole run.
      def uncached_rows(scope)
        Assets::Value.uncached { scope.order(:asset_id, :date).pluck(*@columns) }
      end

      def append(rows)
        rows.chunk_while { |a, b| a.first == b.first }.each do |chunk|
          @series.fetch(chunk.first.first).append(chunk.map { |row| Bar.new(*row) })
        end
      end
    end
  end
end
