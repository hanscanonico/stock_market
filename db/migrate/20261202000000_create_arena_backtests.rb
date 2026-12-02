# frozen_string_literal: true

# Backtests live apart from the live arena_* tables, so leaderboards and rank_cohort! cannot see them.
class CreateArenaBacktests < ActiveRecord::Migration[8.1]
  def change
    create_table :arena_backtests do |t|
      t.references :user, null: false, foreign_key: true
      t.string :token, null: false
      t.string :fingerprint, null: false
      t.string :strategy_key, null: false
      t.string :horizon, null: false
      t.jsonb :config, null: false, default: {}
      t.date :starts_on, null: false
      t.date :ends_on, null: false
      t.date :data_through
      t.boolean :through_latest, null: false, default: false
      t.string :status, null: false, default: "queued"
      t.decimal :final_value
      t.decimal :total_return_pct
      t.integer :rounds_count
      t.integer :winning_rounds_count
      t.decimal :best_round_pct
      t.decimal :worst_round_pct
      t.decimal :average_round_pct
      t.decimal :fees_paid
      t.jsonb :equity, null: false, default: []
      t.string :benchmark_symbol
      t.jsonb :benchmark, null: false, default: []
      t.jsonb :skips, null: false, default: {}
      t.text :error
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
    end
    add_index :arena_backtests, :token, unique: true
    add_index :arena_backtests, %i[user_id fingerprint]
    add_index :arena_backtests, %i[user_id created_at]

    create_table :arena_backtest_rounds do |t|
      t.references :arena_backtest, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.integer :position, null: false
      t.date :started_on, null: false
      t.date :ends_on
      t.string :status, null: false
      t.decimal :starting_cash, precision: 18, scale: 2, null: false
      t.decimal :final_value, precision: 18, scale: 2
      t.decimal :return_pct, precision: 12, scale: 4
      t.decimal :fees_paid, precision: 18, scale: 2, null: false
      t.integer :trades_count, null: false
      t.jsonb :trades, null: false, default: []
    end
    add_index :arena_backtest_rounds, %i[arena_backtest_id position], unique: true
  end
end
