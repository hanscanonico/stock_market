# frozen_string_literal: true

# What Arena::TradeRecord.of makes of the trades already stored.
class FillInTheTradeRecordOfPastArenaBacktests < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      WITH runs AS MATERIALIZED (
        SELECT id, jsonb_array_length(config -> 'symbols') = 1 AS one_asset,
               (equity -> 0 ->> 0)::date AS first_day, (equity -> -1 ->> 0)::date AS last_day
        FROM arena_backtests WHERE horizon = 'continuous' AND status = 'succeeded'
      ), traded AS (
        SELECT runs.*, t.trade ->> 'asset_id' AS asset_id, t.trade ->> 'side' AS side, t.position,
               (t.trade ->> 'cash_delta')::numeric AS cash, (t.trade ->> 'executed_on')::date AS day
        FROM runs
        JOIN arena_backtest_rounds r ON r.arena_backtest_id = runs.id
        CROSS JOIN LATERAL jsonb_array_elements(r.trades) WITH ORDINALITY t(trade, position)
      ), paired AS (
        SELECT *, LEAD(cash) OVER own AS sale_cash, LEAD(day) OVER own AS sale_day
        FROM traded WINDOW own AS (PARTITION BY id, asset_id ORDER BY position)
      ), held AS (
        SELECT *, (sale_cash + cash) * 100 / NULLIF(-cash, 0) AS return_pct FROM paired WHERE side = 'buy'
      ), records AS (
        SELECT id, COUNT(return_pct) AS closed, COUNT(*) FILTER (WHERE return_pct > 0) AS won,
               ROUND(AVG(return_pct) FILTER (WHERE return_pct > 0), 4) AS average_win,
               ROUND(AVG(return_pct) FILTER (WHERE return_pct <= 0), 4) AS average_loss,
               CASE WHEN BOOL_AND(one_asset) THEN
                 ROUND(SUM(COALESCE(sale_day, last_day) - day) * 100.0 / NULLIF(MAX(last_day - first_day), 0), 4)
               END AS invested
        FROM held GROUP BY id
      )
      UPDATE arena_backtests SET closed_trades_count = closed, winning_trades_count = won, average_win_pct = average_win,
                                 average_loss_pct = average_loss, days_invested_pct = invested
      FROM records WHERE records.id = arena_backtests.id
    SQL
  end

  def down; end
end
