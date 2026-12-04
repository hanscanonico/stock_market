# frozen_string_literal: true

# A one-day round was one close-to-close move: noise the strategies could not act on. Users' public day agents
# move to the one-week board; house agents for the new horizons are created here.
class RetireTheDayArenaHorizon < ActiveRecord::Migration[8.1]
  DAY_ROUNDS = "SELECT id FROM arena_rounds WHERE horizon = 'day'"
  HOUSE_DAY_AGENTS = "SELECT id FROM arena_agents WHERE horizon = 'day' AND user_id IS NULL"

  def up
    %w[arena_positions arena_trades arena_snapshots].each do |table|
      execute("DELETE FROM #{table} WHERE arena_round_id IN (#{DAY_ROUNDS})")
    end
    execute("DELETE FROM arena_rounds WHERE horizon = 'day'")
    execute("DELETE FROM arena_decisions WHERE arena_agent_id IN (#{HOUSE_DAY_AGENTS})")
    execute("DELETE FROM arena_agents WHERE id IN (#{HOUSE_DAY_AGENTS})")
    execute("UPDATE arena_agents SET horizon = 'week', updated_at = NOW() WHERE horizon = 'day'")
    execute("DELETE FROM arena_backtests WHERE horizon = 'day'")
    Arena::BootstrapService.call if Arena::Agent.exists?(user_id: nil)
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
