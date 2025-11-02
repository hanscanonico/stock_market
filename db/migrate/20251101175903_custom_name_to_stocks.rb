# frozen_string_literal: true

class CustomNameToStocks < ActiveRecord::Migration[8.0]
  def change
    add_column :stocks, :custom_name, :string
  end
end
