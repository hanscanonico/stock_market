# frozen_string_literal: true

# The Arena bought EQQQ.L at a price nobody traded at. The same money buys more shares at the close before, so
# cash, fees and portfolio values stay as they are.
class RestateArenaBuysAtTheLastRealEqqqClose < ActiveRecord::Migration[8.1]
  WRONG = "669.5423"
  REAL = "520.55"
  SINCE = "'2026-12-18'"

  def up
    execute(<<~SQL.squish)
      UPDATE arena_trades bought
      SET shares = ROUND(shares * #{WRONG} / #{REAL}, 8), price = #{REAL}, updated_at = CURRENT_TIMESTAMP
      WHERE #{bought('executed_on')} AND price = #{WRONG}
    SQL
    execute(<<~SQL.squish)
      UPDATE arena_positions bought
      SET shares = ROUND(shares * #{WRONG} / #{REAL}, 8), entry_price = #{REAL},
          entry_usd_price = entry_usd_price * #{REAL} / #{WRONG}, updated_at = CURRENT_TIMESTAMP
      WHERE #{bought('entry_date')} AND entry_price = #{WRONG}
    SQL
  end

  def down; end

  private

  # A round that has sold since keeps its books: its sell was for the old number of shares.
  def bought(day)
    <<~SQL.squish
      bought.asset_id = (SELECT id FROM assets WHERE symbol = 'EQQQ.L') AND bought.#{day} >= #{SINCE}
      AND NOT EXISTS (
        SELECT 1 FROM arena_trades sold
        WHERE sold.arena_round_id = bought.arena_round_id AND sold.asset_id = bought.asset_id
          AND sold.side = 'sell' AND sold.executed_on >= #{SINCE}
      )
    SQL
  end
end
