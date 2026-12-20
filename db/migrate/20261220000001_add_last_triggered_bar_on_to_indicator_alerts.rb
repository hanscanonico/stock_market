# frozen_string_literal: true

class AddLastTriggeredBarOnToIndicatorAlerts < ActiveRecord::Migration[8.0]
  def change
    add_column :indicator_alerts, :last_triggered_bar_on, :date
  end
end
