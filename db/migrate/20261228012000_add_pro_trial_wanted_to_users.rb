# frozen_string_literal: true

class AddProTrialWantedToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :pro_trial_wanted, :boolean, null: false, default: false
  end
end
