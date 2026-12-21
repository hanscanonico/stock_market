# frozen_string_literal: true

class AddEvenSplitToArenaBacktests < ActiveRecord::Migration[8.1]
  def change
    change_table :arena_backtests, bulk: true do |t|
      t.jsonb :even_split, null: false, default: []
      t.integer :even_split_size
      t.jsonb :late_starts, null: false, default: []
      t.decimal :benchmark_return_pct
    end
    up_only do
      execute <<~SQL.squish
        UPDATE arena_backtests SET benchmark_return_pct = ((benchmark->-1->>1)::numeric / 100000 - 1) * 100
        WHERE jsonb_array_length(benchmark) > 0
      SQL
    end
  end
end
