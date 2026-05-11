# frozen_string_literal: true

class SlimPerTypeTables < ActiveRecord::Migration[8.0]
  SHARED_COLUMNS = %i[
    symbol name description custom_name currency
    asset_values_count last_synced_at
    current_price current_price_date daily_change_percent
  ].freeze

  TYPED_TABLES = %w[stocks cryptos indexes foreign_exchanges commodities interest_rates bonds etfs].freeze

  def up
    execute "DROP VIEW IF EXISTS all_assets"

    TYPED_TABLES.each do |table|
      remove_columns table, *SHARED_COLUMNS
    end
    # Remove indexes that referenced the now-dropped columns
    # (Rails would have already dropped them as part of remove_columns if they're simple column indexes,
    #  but composite or expression indexes need explicit removal)
    remove_index :stocks,           name: "index_stocks_on_lower_name"           if index_exists?(:stocks, nil, name: "index_stocks_on_lower_name")
    remove_index :cryptos,          name: "index_cryptos_on_lower_name"          if index_exists?(:cryptos, nil, name: "index_cryptos_on_lower_name")
    remove_index :indexes,          name: "index_indexes_on_lower_name"          if index_exists?(:indexes, nil, name: "index_indexes_on_lower_name")
    remove_index :foreign_exchanges, name: "index_foreign_exchanges_on_lower_name" if index_exists?(:foreign_exchanges, nil, name: "index_foreign_exchanges_on_lower_name")
    remove_index :commodities,      name: "index_commodities_on_lower_name"      if index_exists?(:commodities, nil, name: "index_commodities_on_lower_name")
    remove_index :interest_rates,   name: "index_interest_rates_on_lower_name"   if index_exists?(:interest_rates, nil, name: "index_interest_rates_on_lower_name")
    remove_index :bonds,            name: "index_bonds_on_lower_name"            if index_exists?(:bonds, nil, name: "index_bonds_on_lower_name")
    remove_index :etfs,             name: "index_etfs_on_lower_name"             if index_exists?(:etfs, nil, name: "index_etfs_on_lower_name")
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
