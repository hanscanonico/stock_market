# frozen_string_literal: true

module Arena
  # What each asset did after some agents bought it, beside the S&P 500 between the same two closes.
  # Stored closes and not the ledger's fills: the first weeks often filled at the close of the session before.
  class PurchaseOutcomesService
    include Callable

    # Only a purchase whose asset has closed again since is measured. The changes are averages over those, in %.
    Row = Data.define(:asset_id, :bought, :measured, :beat, :change, :benchmark, :since)

    SQL = <<~SQL.squish
      WITH purchases AS (
        SELECT positions.asset_id, positions.entry_date,
               LEAST(COALESCE(positions.exit_date, rounds.ends_on), :on) AS out_on
        FROM arena_positions positions
        JOIN arena_rounds rounds ON rounds.id = positions.arena_round_id
        WHERE rounds.arena_agent_id IN (:agent_ids) AND positions.entry_date <= :on
      ), changes AS (
        SELECT purchases.asset_id, purchases.entry_date,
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
      SELECT asset_id, COUNT(*), COUNT(change - benchmark), COUNT(*) FILTER (WHERE change > benchmark),
             AVG(change) FILTER (WHERE benchmark IS NOT NULL), AVG(benchmark) FILTER (WHERE change IS NOT NULL),
             MIN(entry_date)
      FROM changes
      GROUP BY asset_id
      ORDER BY COUNT(*) DESC, asset_id
    SQL

    def initialize(agent_ids:, on:)
      @agent_ids = agent_ids
      @on = on
    end

    def call
      return [] if @agent_ids.empty? || @on.nil?

      Assets::Value.connection.select_rows(query).map { |values| Row.new(*values) }
    end

    private

    def query
      Assets::Value.sanitize_sql([SQL, { agent_ids: @agent_ids, on: @on, benchmark_id: benchmark_id }])
    end

    def benchmark_id
      Asset.where(symbol: Benchmark::SYMBOL).pick(:id)
    end
  end
end
