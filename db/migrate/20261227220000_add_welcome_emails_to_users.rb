# frozen_string_literal: true

# Left empty for the members who confirmed before: the series is for new members only (ADR 0039).
class AddWelcomeEmailsToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.date :welcome_emails_from
      t.integer :welcome_emails_step, default: 0, null: false
    end
  end
end
