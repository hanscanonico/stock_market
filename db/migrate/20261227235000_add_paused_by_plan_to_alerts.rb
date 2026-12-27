# frozen_string_literal: true

class AddPausedByPlanToAlerts < ActiveRecord::Migration[8.1]
  def change
    %i[indicator_alerts price_alerts].each do |alerts|
      add_column alerts, :paused_by_plan, :boolean, default: false, null: false
      add_check_constraint alerts, "NOT (active AND paused_by_plan)", name: "#{alerts}_paused_by_plan_are_off"
    end
  end
end
