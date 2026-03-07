# frozen_string_literal: true

class AddIndexesToForeignExchanges < ActiveRecord::Migration[8.0]
  def change
    add_index :foreign_exchanges, :base_currency
    add_index :foreign_exchanges, :quote_currency
  end
end
