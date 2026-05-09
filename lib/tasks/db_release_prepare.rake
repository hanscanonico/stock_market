# frozen_string_literal: true

namespace :db do
  desc "Terminate any stale backends holding migration advisory locks before deploying"
  task release_prepare: :environment do
    result = ActiveRecord::Base.connection.execute(<<~SQL)
      SELECT pg_terminate_backend(pid)
      FROM pg_locks
      WHERE locktype = 'advisory'
        AND granted = true
        AND pid != pg_backend_pid()
    SQL
    terminated = result.to_a.count { |r| r["pg_terminate_backend"] }
    puts "Terminated #{terminated} stale backend(s) holding advisory locks." if terminated > 0
  end
end
