# frozen_string_literal: true

class CreateSharePictures < ActiveRecord::Migration[8.1]
  def change
    create_table :share_pictures do |t|
      t.string :kind, null: false
      t.string :subject, null: false
      t.string :locale, null: false
      t.string :version, null: false
      t.binary :png, null: false
      t.timestamps
    end
    add_index :share_pictures, %i[kind subject locale], unique: true
    add_index :share_pictures, %i[kind updated_at]
    add_index :share_pictures, :updated_at
  end
end
