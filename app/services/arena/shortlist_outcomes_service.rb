# frozen_string_literal: true

module Arena
  # What the names each house analyst offered to some agents' succeeded decisions did over the next four weeks, chosen
  # or not, beside the S&P 500 between the same two closes.
  class ShortlistOutcomesService
    include Callable
    include CachedRead

    DAYS = 28
    NEAR_DAYS = 7

    # A case: a name offered from one close, to its last close of the four weeks or to a takeover's cash held to their
    # end (docs/adr/0016-cash-takeovers.md). One with neither is left out. Changes are averages, in %.
    Row = Data.define(:analyst, :cases, :beat, :change, :benchmark, :paid_out, :left_out) do
      def beat_pct = beat * 100.0 / cases
    end

    BY_ANALYST = <<~SQL.squish
      WITH offered AS (
        SELECT DISTINCT decisions.as_of, offers.asset_id, analyst
        FROM arena_offers offers
        JOIN arena_decisions decisions ON decisions.id = offers.arena_decision_id
        CROSS JOIN LATERAL unnest(offers.analysts) AS analyst
        WHERE decisions.arena_agent_id IN (:agent_ids) AND decisions.status = 'succeeded'
      ), cases AS (
        SELECT DISTINCT offered.analyst, offered.asset_id, start.date AS start_on, start.close
        FROM offered
        CROSS JOIN LATERAL (
          SELECT date, close FROM asset_values
          WHERE asset_id = offered.asset_id AND date <= offered.as_of AND close > 0
          ORDER BY date DESC LIMIT 1
        ) start
        WHERE start.date + :days <= :newest
      ), ends AS (
        SELECT cases.*, deals.cash_per_share AS cash, after.date AS last_on, after.close AS last_close
        FROM cases
        JOIN assets ON assets.id = cases.asset_id
        LEFT JOIN jsonb_to_recordset(CAST(:deals AS jsonb)) AS deals(symbol text, closed_on date, cash_per_share numeric)
          ON deals.symbol = assets.symbol AND deals.closed_on > cases.start_on AND deals.closed_on <= cases.start_on + :days
        LEFT JOIN LATERAL (
          SELECT date, close FROM asset_values
          WHERE asset_id = cases.asset_id AND date > cases.start_on AND date <= cases.start_on + :days AND close > 0
          ORDER BY date DESC LIMIT 1
        ) after ON TRUE
      ), measured AS (
        SELECT analyst, start_on, close, cash IS NOT NULL AS paid_out,
               CASE WHEN cash IS NOT NULL THEN cash WHEN last_on >= start_on + :days - :near THEN last_close END AS value,
               CASE WHEN cash IS NOT NULL THEN start_on + :days ELSE last_on END AS end_on
        FROM ends
      ), changes AS (
        SELECT measured.analyst, measured.paid_out, (measured.value / measured.close - 1) * 100 AS change,
               (index_after.close / index_before.close - 1) * 100 AS benchmark
        FROM measured
        CROSS JOIN LATERAL (
          SELECT close FROM asset_values
          WHERE asset_id = :benchmark_id AND date <= measured.start_on AND close > 0
          ORDER BY date DESC LIMIT 1
        ) index_before
        LEFT JOIN LATERAL (
          SELECT close FROM asset_values
          WHERE asset_id = :benchmark_id AND date <= measured.end_on AND close > 0
          ORDER BY date DESC LIMIT 1
        ) index_after ON TRUE
      )
      SELECT analyst, COUNT(change), COUNT(*) FILTER (WHERE change > benchmark), AVG(change),
             AVG(benchmark) FILTER (WHERE change IS NOT NULL), COUNT(*) FILTER (WHERE paid_out),
             COUNT(*) FILTER (WHERE change IS NULL)
      FROM changes
      GROUP BY analyst
    SQL

    def initialize(agent_ids:)
      @agent_ids = agent_ids
    end

    def call
      cache_read("arena/shortlist_outcomes", fingerprint, @agent_ids.sort) do
        Decision.connection.select_rows(
          Decision.sanitize_sql([BY_ANALYST, { agent_ids: @agent_ids, days: DAYS, near: NEAR_DAYS,
                                               newest: newest_benchmark_close, benchmark_id: benchmark_id,
                                               deals: deals.to_json }])
        ).map { |values| Row.new(*values) }
      end
    end

    private

    def fingerprint = "#{Decision.where(arena_agent_id: @agent_ids).maximum(:id)}-#{newest_benchmark_close}"

    def deals = AssetTakeover::REGISTRY.values.map(&:to_h)

    def benchmark_id
      @benchmark_id ||= Asset.where(symbol: Benchmark::SYMBOL).pick(:id)
    end

    # No case is measured before its four weeks have passed for the index too.
    def newest_benchmark_close
      @newest_benchmark_close ||= Assets::Value.where(asset_id: benchmark_id).maximum(:date)
    end
  end
end
