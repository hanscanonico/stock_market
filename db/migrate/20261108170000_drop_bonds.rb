# frozen_string_literal: true

class DropBonds < ActiveRecord::Migration[8.1]
  def change
    drop_table :bonds, &:timestamps
  end
end
