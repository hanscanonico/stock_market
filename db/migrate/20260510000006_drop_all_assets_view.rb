# frozen_string_literal: true

class DropAllAssetsView < ActiveRecord::Migration[8.0]
  def up
    execute "DROP VIEW IF EXISTS all_assets"
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
