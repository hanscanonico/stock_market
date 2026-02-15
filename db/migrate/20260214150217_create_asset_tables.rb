# frozen_string_literal: true

class CreateAssetTables < ActiveRecord::Migration[8.0]
  def change
    # Cryptos
    create_table :cryptos do |t|
      t.string :symbol, null: false
      t.string :name, null: false
      t.text :description
      t.string :custom_name
      t.integer :asset_values_count, default: 0, null: false
      t.datetime :last_synced_at
      t.decimal :current_price, precision: 10, scale: 4
      t.date :current_price_date
      t.decimal :daily_change_percent, precision: 10, scale: 2

      t.timestamps
    end

    add_index :cryptos, :symbol, unique: true
    add_index :cryptos, :last_synced_at
    add_index :cryptos, :current_price_date
    add_index :cryptos, "lower((name)::text)", name: "index_cryptos_on_lower_name"

    # Indexes
    create_table :indexes do |t|
      t.string :symbol, null: false
      t.string :name, null: false
      t.text :description
      t.string :custom_name
      t.integer :asset_values_count, default: 0, null: false
      t.datetime :last_synced_at
      t.decimal :current_price, precision: 10, scale: 4
      t.date :current_price_date
      t.decimal :daily_change_percent, precision: 10, scale: 2

      t.timestamps
    end

    add_index :indexes, :symbol, unique: true
    add_index :indexes, :last_synced_at
    add_index :indexes, :current_price_date
    add_index :indexes, "lower((name)::text)", name: "index_indexes_on_lower_name"

    # Foreign Exchanges
    create_table :foreign_exchanges do |t|
      t.string :symbol, null: false
      t.string :name, null: false
      t.text :description
      t.string :custom_name
      t.integer :asset_values_count, default: 0, null: false
      t.datetime :last_synced_at
      t.decimal :current_price, precision: 10, scale: 4
      t.date :current_price_date
      t.decimal :daily_change_percent, precision: 10, scale: 2

      t.timestamps
    end

    add_index :foreign_exchanges, :symbol, unique: true
    add_index :foreign_exchanges, :last_synced_at
    add_index :foreign_exchanges, :current_price_date
    add_index :foreign_exchanges, "lower((name)::text)", name: "index_foreign_exchanges_on_lower_name"

    # Commodities
    create_table :commodities do |t|
      t.string :symbol, null: false
      t.string :name, null: false
      t.text :description
      t.string :custom_name
      t.integer :asset_values_count, default: 0, null: false
      t.datetime :last_synced_at
      t.decimal :current_price, precision: 10, scale: 4
      t.date :current_price_date
      t.decimal :daily_change_percent, precision: 10, scale: 2

      t.timestamps
    end

    add_index :commodities, :symbol, unique: true
    add_index :commodities, :last_synced_at
    add_index :commodities, :current_price_date
    add_index :commodities, "lower((name)::text)", name: "index_commodities_on_lower_name"

    # Interest Rates
    create_table :interest_rates do |t|
      t.string :symbol, null: false
      t.string :name, null: false
      t.text :description
      t.string :custom_name
      t.integer :asset_values_count, default: 0, null: false
      t.datetime :last_synced_at
      t.decimal :current_price, precision: 10, scale: 4
      t.date :current_price_date
      t.decimal :daily_change_percent, precision: 10, scale: 2

      t.timestamps
    end

    add_index :interest_rates, :symbol, unique: true
    add_index :interest_rates, :last_synced_at
    add_index :interest_rates, :current_price_date
    add_index :interest_rates, "lower((name)::text)", name: "index_interest_rates_on_lower_name"

    # Bonds
    create_table :bonds do |t|
      t.string :symbol, null: false
      t.string :name, null: false
      t.text :description
      t.string :custom_name
      t.integer :asset_values_count, default: 0, null: false
      t.datetime :last_synced_at
      t.decimal :current_price, precision: 10, scale: 4
      t.date :current_price_date
      t.decimal :daily_change_percent, precision: 10, scale: 2

      t.timestamps
    end

    add_index :bonds, :symbol, unique: true
    add_index :bonds, :last_synced_at
    add_index :bonds, :current_price_date
    add_index :bonds, "lower((name)::text)", name: "index_bonds_on_lower_name"
  end
end
