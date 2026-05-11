# frozen_string_literal: true

class CreateAssetsTable < ActiveRecord::Migration[8.0]
  def up
    # Guard: abort if any cross-type symbol collisions remain (M0 must have run first)
    collision_sql = <<~SQL
      SELECT symbol, count(*) AS cnt
      FROM (
        SELECT symbol FROM stocks UNION ALL SELECT symbol FROM cryptos
        UNION ALL SELECT symbol FROM indexes UNION ALL SELECT symbol FROM foreign_exchanges
        UNION ALL SELECT symbol FROM commodities UNION ALL SELECT symbol FROM interest_rates
        UNION ALL SELECT symbol FROM bonds UNION ALL SELECT symbol FROM etfs
      ) all_syms
      GROUP BY symbol HAVING count(*) > 1
    SQL

    collisions = execute(collision_sql).to_a
    raise "Symbol collisions exist: #{collisions.inspect}. Run M0 cleanup first." if collisions.any?

    create_table :assets do |t|
      t.string  :assetable_type, null: false
      t.bigint  :assetable_id,   null: false
      t.string  :symbol,         null: false
      t.string  :name,           null: false
      t.text    :description
      t.string  :custom_name
      t.string  :currency
      t.integer :asset_values_count, default: 0, null: false
      t.datetime :last_synced_at
      t.decimal :current_price,         precision: 10, scale: 4
      t.date    :current_price_date
      t.decimal :daily_change_percent,  precision: 10, scale: 2

      t.timestamps
    end

    add_index :assets, %i[assetable_type assetable_id], unique: true, name: "index_assets_on_assetable"
    add_index :assets, :symbol, unique: true
    add_index :assets, "lower((name)::text)", name: "index_assets_on_lower_name"
    add_index :assets, :last_synced_at
    add_index :assets, :current_price_date
  end

  def down
    drop_table :assets
  end
end
