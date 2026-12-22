# frozen_string_literal: true

# The Arena bought EQQQ.L at a price nobody traded at. The same money buys more shares at the close before, so
# cash, fees and portfolio values stay as they are.
class RestateArenaBuysAtTheLastRealEqqqClose < ActiveRecord::Migration[8.1]
  WRONG = "669.5423"
  REAL = "520.55"
  DAYS = "'2026-12-20' AND '2026-12-21'"

  def up
    execute(<<~SQL.squish)
      UPDATE arena_trades
      SET shares = ROUND(shares * #{WRONG} / #{REAL}, 8), price = #{REAL}, updated_at = CURRENT_TIMESTAMP
      WHERE #{bought('executed_on')} AND price = #{WRONG}
    SQL
    execute(<<~SQL.squish)
      UPDATE arena_positions
      SET shares = ROUND(shares * #{WRONG} / #{REAL}, 8), entry_price = #{REAL},
          entry_usd_price = entry_usd_price * #{REAL} / #{WRONG}, updated_at = CURRENT_TIMESTAMP
      WHERE #{bought('entry_date')} AND entry_price = #{WRONG}
    SQL
  end

  def down; end

  private

  def bought(day)
    "asset_id = (SELECT id FROM assets WHERE symbol = 'EQQQ.L') AND #{day} BETWEEN #{DAYS}"
  end
end
