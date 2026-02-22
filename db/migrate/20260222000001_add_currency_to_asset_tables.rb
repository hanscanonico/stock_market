# frozen_string_literal: true

class AddCurrencyToAssetTables < ActiveRecord::Migration[8.0]
  def change
    %i[stocks cryptos indexes commodities interest_rates bonds].each do |table|
      add_column table, :currency, :string, null: false, default: "USD"
    end

    # foreign_exchanges stores a currency pair, so it gets base + quote columns
    add_column :foreign_exchanges, :currency, :string, null: false, default: "USD"
    add_column :foreign_exchanges, :base_currency, :string
    add_column :foreign_exchanges, :quote_currency, :string
  end
end
