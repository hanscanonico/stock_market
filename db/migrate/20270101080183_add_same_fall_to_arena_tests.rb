# frozen_string_literal: true

class AddSameFallToArenaTests < ActiveRecord::Migration[8.1]
  def change
    %i[arena_backtests arena_stock_results].each do |table|
      add_column table, :same_fall_share_pct, :numeric
      add_column table, :same_fall_value, :numeric
    end
  end
end
