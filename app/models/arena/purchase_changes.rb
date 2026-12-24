# frozen_string_literal: true

module Arena
  # The purchases made in some rounds, each with what its asset did next and the S&P 500 between the same two closes.
  # Stored closes and not the ledger's fills: the first weeks often filled at the close of the session before.
  class PurchaseChanges
    # One row per purchase, in +changes+. Without a later close, measured_to and both changes are null.
    SQL = <<~SQL.squish
      WITH purchases AS (
        SELECT positions.arena_round_id, positions.asset_id, positions.entry_date, positions.exit_date,
               LEAST(COALESCE(positions.exit_date, settlement.valued_on), :newest) AS out_on
        FROM arena_positions positions
        JOIN arena_rounds rounds ON rounds.id = positions.arena_round_id
        LEFT JOIN LATERAL (
          SELECT COALESCE(MAX(date), rounds.ends_on) AS valued_on FROM arena_snapshots
          WHERE arena_round_id = rounds.id
          HAVING rounds.status = 'settled'
        ) settlement ON TRUE
        WHERE rounds.id IN (:round_ids) AND (:asset_id IS NULL OR positions.asset_id = :asset_id)
      ), changes AS (
        SELECT purchases.*, before.date AS measured_from, after.date AS measured_to,
               before.close AS paid, index_before.close AS index_paid,
               (after.close / before.close - 1) * 100 AS change,
               (index_after.close / index_before.close - 1) * 100 AS benchmark
        FROM purchases
        LEFT JOIN LATERAL (
          SELECT close, date FROM asset_values
          WHERE asset_id = purchases.asset_id AND date <= purchases.entry_date AND close > 0
          ORDER BY date DESC LIMIT 1
        ) before ON TRUE
        LEFT JOIN LATERAL (
          SELECT close, date FROM asset_values
          WHERE asset_id = purchases.asset_id AND date <= purchases.out_on AND date > before.date AND close > 0
          ORDER BY date DESC LIMIT 1
        ) after ON TRUE
        LEFT JOIN LATERAL (
          SELECT close FROM asset_values
          WHERE asset_id = :benchmark_id AND date <= before.date AND close > 0
          ORDER BY date DESC LIMIT 1
        ) index_before ON TRUE
        LEFT JOIN LATERAL (
          SELECT close FROM asset_values
          WHERE asset_id = :benchmark_id AND date <= after.date AND close > 0
          ORDER BY date DESC LIMIT 1
        ) index_after ON TRUE
      )
    SQL

    def initialize(round_ids:, asset_id: nil)
      @round_ids = round_ids
      @asset_id = asset_id
    end

    # +select+ reads from +changes+.
    def rows(select)
      return [] if @round_ids.empty? || newest_benchmark_close.nil?

      Assets::Value.connection.select_rows(
        Assets::Value.sanitize_sql(["#{SQL} #{select}", { round_ids: @round_ids, asset_id: @asset_id,
                                                          newest: newest_benchmark_close, benchmark_id: benchmark_id }])
      )
    end

    private

    def benchmark_id
      @benchmark_id ||= Asset.where(symbol: Benchmark::SYMBOL).pick(:id)
    end

    # Nothing is measured past it, or an index that stopped updating would read as one that didn't move.
    def newest_benchmark_close
      @newest_benchmark_close ||= Assets::Value.where(asset_id: benchmark_id).maximum(:date)
    end
  end
end
