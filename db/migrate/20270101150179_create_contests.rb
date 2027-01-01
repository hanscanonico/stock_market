# frozen_string_literal: true

class CreateContests < ActiveRecord::Migration[8.1]
  def change
    create_table :contests do |t|
      t.string :name, null: false
      t.integer :months, null: false
      t.date :starts_on, null: false
      t.date :ends_on, null: false
      t.string :locale, null: false, default: "en"
      t.string :join_secret, null: false
      t.string :organiser_secret, null: false
      t.bigint :monkey_asset_ids, array: true
      t.bigint :claude_asset_ids, array: true
      t.references :next_contest, foreign_key: { to_table: :contests, on_delete: :nullify }, index: { unique: true }
      t.timestamps
    end
    add_index :contests, :ends_on
    add_index :contests, :join_secret, unique: true
    add_index :contests, :organiser_secret, unique: true
    add_check_constraint :contests, "months IN (1, 3, 12)", name: "contests_months_check"
    add_check_constraint :contests, "char_length(name) <= 40", name: "contests_name_length"
    add_check_constraint :contests, "ends_on > starts_on", name: "contests_dates_check"
    add_check_constraint :contests, "locale IN ('en', 'fr')", name: "contests_locale_check"

    create_table :contest_players do |t|
      t.references :contest, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :nickname, null: false
      t.bigint :asset_ids, array: true, null: false
      t.string :link_secret, null: false
      t.timestamps
    end
    add_index :contest_players, "contest_id, lower(nickname)", unique: true, name: "index_contest_players_on_nickname"
    add_index :contest_players, :link_secret, unique: true
    add_check_constraint :contest_players, "cardinality(asset_ids) = 5", name: "contest_players_five_picks"
    add_check_constraint :contest_players, "char_length(nickname) <= 20", name: "contest_players_nickname_length"
  end
end
