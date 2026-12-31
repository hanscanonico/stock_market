# frozen_string_literal: true

class AddVersionsToArenaBacktests < ActiveRecord::Migration[8.1]
  def up
    change_table :arena_backtests, bulk: true do |table|
      table.string :traded_symbols
      table.string :rules_key
      table.index %i[user_id traded_symbols]
    end

    Arena::Backtest.reset_column_information
    Arena::Backtest.where.not(user_id: nil).select(:id, :strategy_key, :horizon, :config).find_each do |backtest|
      backtest.update_columns(traded_symbols: backtest.universe_symbols.sort.join(" ").presence,
                              rules_key: Arena::Versions.rules_key(strategy_key: backtest.strategy_key,
                                                                   horizon: backtest.horizon, config: backtest.config))
    end
  end

  def down
    change_table(:arena_backtests, bulk: true) { |table| table.remove :rules_key, :traded_symbols }
  end
end
