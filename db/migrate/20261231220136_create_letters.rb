# frozen_string_literal: true

class CreateLetters < ActiveRecord::Migration[8.1]
  def change
    create_table :letters do |t|
      t.string :email, null: false
      t.text :body, null: false
      t.integer :fall, null: false
      t.string :locale, null: false
      t.date :written_on, null: false
      t.date :after_date
      t.datetime :confirmed_at
      t.datetime :reminded_at
      t.string :link_secret, null: false
      t.datetime :attempted_at
      t.datetime :held_at
      t.integer :refusals, null: false, default: 0
      t.datetime :first_refused_at
      t.timestamps
    end
    add_index :letters, :email
    add_index :letters, :confirmed_at
    add_index :letters, :link_secret, unique: true
    add_check_constraint :letters, "fall IN (10, 20)", name: "letters_fall_check"

    create_table :letter_tallies do |t|
      t.date :day, null: false
      t.string :event, null: false
      t.integer :count, null: false, default: 0
      t.timestamps
    end
    add_index :letter_tallies, %i[day event], unique: true

    create_table :letter_mailboxes do |t|
      t.string :digest, null: false
      t.datetime :created_at, null: false
    end
    add_index :letter_mailboxes, %i[digest created_at]
    add_index :letter_mailboxes, :created_at
  end
end
