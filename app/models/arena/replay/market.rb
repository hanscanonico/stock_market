# frozen_string_literal: true

module Arena
  module Replay
    # Arena::StoredMarket's in-memory twin. Loads bars a chunk at a time and keeps only the trailing window, so a
    # 24-year replay holds about two years of bars; days must be visited in order.
    class Market
      Bar = Data.define(:asset_id, :date, :close, :volume)
      KEEP_ROWS = RecentWindowService::DEFAULT_ROWS
      CHUNK_DAYS = 366
      COLUMNS = %i[asset_id date close volume].freeze

      HISTORY_SQL = <<~SQL.squish
        (SELECT recent.* FROM unnest(ARRAY[:asset_ids]::bigint[]) AS wanted(asset_id)
         CROSS JOIN LATERAL (
           SELECT asset_id, date, close, volume FROM asset_values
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
        end

        def append(bars) = @bars.concat(bars)

        def seek(on)
          @visible += 1 while @visible < @bars.size && @bars[@visible].date <= on
        end

        def trim(keep)
          drop = @visible - keep
          return unless drop.positive?

          @bars = @bars.drop(drop)
          @visible -= drop
        end

        def window(rows) = @bars[[@visible - rows, 0].max...@visible]
        def last = @visible.zero? ? nil : @bars[@visible - 1]
        def prior = @visible < 2 ? nil : @bars[@visible - 2]
        def before_prior = @visible < 3 ? nil : @bars[@visible - 3]
      end

      attr_reader :trading_days

      def initialize(agent:, starts_on:, ends_on:)
        @candidates = UniverseService.candidates(agent).to_a
        @series = @candidates.to_h { |asset| [asset.id, Series.new] }
        @ends_on = ends_on
        @trading_days = Assets::Value.where(date: starts_on..ends_on).distinct.order(:date).pluck(:date)
        @fx = FxRates.new(@candidates.map(&:currency_or_usd).uniq, ends_on: ends_on)
        append(history_before(starts_on))
        @loaded_through = starts_on - 1
      end

      def universe(_agent, on:)
        seek(on)
        @candidates.select do |asset|
          series = @series[asset.id]
          UniverseService.tradeable?(asset, bars_on_or_before: series.visible, last_date: series.last&.date, as_of: on)
        end
      end

      def windows(assets, on:, rows:)
        raise ArgumentError, "a #{rows}-row window exceeds the #{KEEP_ROWS} rows kept" if rows > KEEP_ROWS

        seek(on)
        assets.index_with { |asset| @series[asset.id].window(rows) }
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

      def usd_rates(currencies, on:)
        @fx.rates(currencies, on: on)
      end

      private

      def seek(on)
        return if on == @on
        raise ArgumentError, "a replay visits days in order (#{on} after #{@on})" if @on && on < @on

        load_through(on) if on > @loaded_through
        @series.each_value { |series| series.seek(on) }
        @on = on
      end

      def load_through(on)
        @series.each_value { |series| series.trim(KEEP_ROWS) }
        to = (@loaded_through + CHUNK_DAYS).clamp(on, @ends_on)
        append(uncached_rows(Assets::Value.where(asset_id: @series.keys, date: (@loaded_through + 1)..to)))
        @loaded_through = to
      end

      def history_before(starts_on)
        from = ActiveRecord::Base.sanitize_sql(
          [HISTORY_SQL, { asset_ids: @series.keys, starts_on: starts_on, rows: KEEP_ROWS }]
        )
        uncached_rows(Assets::Value.unscoped.from(Arel.sql(from)))
      end

      # A job runs under the query cache, which would hold every chunk for the whole run.
      def uncached_rows(scope)
        Assets::Value.uncached { scope.order(:asset_id, :date).pluck(*COLUMNS) }
      end

      def append(rows)
        rows.chunk_while { |a, b| a.first == b.first }.each do |chunk|
          @series.fetch(chunk.first.first).append(chunk.map { |row| Bar.new(*row) })
        end
      end
    end
  end
end
