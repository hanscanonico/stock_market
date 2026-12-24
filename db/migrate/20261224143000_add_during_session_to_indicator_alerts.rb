# frozen_string_literal: true

class AddDuringSessionToIndicatorAlerts < ActiveRecord::Migration[8.1]
  def change
    add_column :indicator_alerts, :during_session, :boolean, null: false, default: false
  end
end
