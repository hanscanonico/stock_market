# frozen_string_literal: true

class AddTradeEmailsToArenaAgents < ActiveRecord::Migration[8.1]
  def change
    change_table :arena_agents, bulk: true do |t|
      t.boolean :email_trades, null: false, default: true
      t.datetime :trades_emailed_at
    end
    # Agents already running have months of trades nobody should get in one email.
    up_only { execute "UPDATE arena_agents SET trades_emailed_at = CURRENT_TIMESTAMP" }
  end
end
