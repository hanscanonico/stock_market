# frozen_string_literal: true

# "Claude Opus (Week)" becomes "Claude Opus": pages show the horizon beside the name, in the visitor's language.
class DropTheHorizonFromHouseAgentNames < ActiveRecord::Migration[8.1]
  SUFFIX = "' (' || INITCAP(REPLACE(horizon, '_', ' ')) || ')'"

  def up
    execute("UPDATE arena_agents SET name = REPLACE(name, #{SUFFIX}, '') WHERE user_id IS NULL")
  end

  def down
    execute("UPDATE arena_agents SET name = name || #{SUFFIX} WHERE user_id IS NULL")
  end
end
