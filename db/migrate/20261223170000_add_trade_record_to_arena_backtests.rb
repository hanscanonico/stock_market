# frozen_string_literal: true

# Arena::TradeRecord, stored: a test can hold thousands of trades.
class AddTradeRecordToArenaBacktests < ActiveRecord::Migration[8.1]
  def change
    change_table :arena_backtests, bulk: true do |t|
      t.integer :closed_trades_count
      t.integer :winning_trades_count
      t.decimal :average_win_pct
      t.decimal :average_loss_pct
      t.decimal :days_invested_pct
    end
  end
end
