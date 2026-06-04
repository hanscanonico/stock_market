# frozen_string_literal: true

# Alpha Arena — fake-money trading competition.
# All Arena models live in the +arena_*+ tables via this prefix.
module Arena
  def self.table_name_prefix
    "arena_"
  end
end
