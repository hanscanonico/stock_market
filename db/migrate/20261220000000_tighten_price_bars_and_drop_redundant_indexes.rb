# frozen_string_literal: true

class TightenPriceBarsAndDropRedundantIndexes < ActiveRecord::Migration[8.1]
  PRICE_BAR_COLUMNS = %i[date open high low close volume].freeze

  REDUNDANT_INDEXES = {
    asset_values: :asset_id,
    arena_backtests: :user_id,
    watchlist_items: :user_id,
    user_chart_preferences: :user_id,
    screener_usages: :user_id,
    saved_screener_matches: :saved_screener_id,
    indicator_snapshots: :asset_id,
    indicator_alerts: %i[asset_id user_id],
    asset_sync_attempts: :asset_sync_run_id
  }.freeze

  def change
    PRICE_BAR_COLUMNS.each { |column| change_column_null :asset_values, column, false }

    REDUNDANT_INDEXES.each do |table, columns|
      Array(columns).each { |column| remove_index table, column, name: "index_#{table}_on_#{column}" }
    end
  end
end
