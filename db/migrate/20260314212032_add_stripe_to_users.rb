# frozen_string_literal: true

class AddStripeToUsers < ActiveRecord::Migration[8.0]
  def change
    change_table :users, bulk: true do |t|
      t.string :stripe_customer_id
      t.string :stripe_subscription_id
      t.string :subscription_status
    end

    add_index :users, :stripe_customer_id, unique: true
    add_index :users, :stripe_subscription_id, unique: true
  end
end
