# frozen_string_literal: true

class CreateCrossEmails < ActiveRecord::Migration[8.1]
  def change
    create_table :cross_emails do |t|
      t.string :email, null: false
      t.references :asset, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.boolean :golden, null: false, default: false
      t.date :after_date, null: false
      t.string :locale, null: false
      t.datetime :confirmed_at
      t.text :renewal_token
      t.integer :refusals, null: false, default: 0
      t.datetime :first_refused_at
      t.timestamps
    end
    add_index :cross_emails, %i[email asset_id], unique: true
    add_index :cross_emails, %i[asset_id confirmed_at]
    add_index :cross_emails, :created_at

    create_table :cross_email_tallies do |t|
      t.date :day, null: false
      t.string :event, null: false
      t.integer :count, null: false, default: 0
      t.timestamps
    end
    add_index :cross_email_tallies, %i[day event], unique: true

    create_table :cross_email_mailboxes do |t|
      t.string :digest, null: false
      t.datetime :created_at, null: false
    end
    add_index :cross_email_mailboxes, %i[digest created_at]
    add_index :cross_email_mailboxes, :created_at
  end
end
