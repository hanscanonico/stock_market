# frozen_string_literal: true

class AddSignupSourceToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.string :signup_source
      t.string :signup_medium
      t.string :signup_campaign
      t.string :signup_landing_path
    end
  end
end
