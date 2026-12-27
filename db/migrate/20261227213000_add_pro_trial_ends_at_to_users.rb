# frozen_string_literal: true

class AddProTrialEndsAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :pro_trial_ends_at, :datetime
  end
end
