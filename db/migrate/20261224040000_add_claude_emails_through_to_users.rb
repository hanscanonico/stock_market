# frozen_string_literal: true

class AddClaudeEmailsThroughToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :claude_emails_through, :date
  end
end
