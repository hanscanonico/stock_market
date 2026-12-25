# frozen_string_literal: true

namespace :db do
  desc "Import the production database over ssh into local development (sanitized for dev use)"
  task import_production: :environment do
    dump_file = Rails.root.join("tmp/production_dump.pgdump")

    puts "⚠️  This will DROP your local development database and replace it with production data."
    print "Are you sure? (y/N) "
    abort("Aborted.") unless $stdin.gets.strip.downcase == "y"

    begin
      puts "\n→ Dumping production database over ssh..."
      dump_size = Maintenance::DumpProductionDatabaseService.call(dump_file:)

      puts "  Dump saved to #{dump_file} (#{(dump_size / 1024.0 / 1024.0).round(1)} MB)"

      # Only the primary dev database is replaced; cache/queue/cable stay untouched
      db_config = ActiveRecord::Base.configurations.configs_for(env_name: "development", name: "primary")
      puts "→ Dropping and recreating #{db_config.database}..."
      ActiveRecord::Base.connection_handler.clear_all_connections!
      ActiveRecord::Base.establish_connection(db_config.configuration_hash.merge(database: "postgres"))
      conn = ActiveRecord::Base.connection
      quoted_db = conn.quote_table_name(db_config.database)
      conn.execute(<<~SQL.squish)
        SELECT pg_terminate_backend(pid)
        FROM pg_stat_activity
        WHERE datname = #{conn.quote(db_config.database)} AND pid <> pg_backend_pid()
      SQL
      conn.execute("DROP DATABASE IF EXISTS #{quoted_db}")
      conn.execute("CREATE DATABASE #{quoted_db}")

      puts "→ Restoring dump into #{db_config.database}..."
      local_env = {}
      local_password = db_config.configuration_hash[:password]
      local_env["PGPASSWORD"] = local_password if local_password.present?
      system(local_env,
             "pg_restore",
             "-h", db_config.host || "localhost",
             "-p", (db_config.configuration_hash[:port] || 5432).to_s,
             "-U", db_config.configuration_hash[:username] || ENV.fetch("USER", nil),
             "-d", db_config.database,
             "--no-owner",
             "--no-acl",
             "--jobs=4",
             dump_file.to_s,
             exception: true)

      puts "→ Sanitizing production-specific data..."
      ActiveRecord::Base.establish_connection(db_config)
      conn = ActiveRecord::Base.connection

      # The restored metadata claims "production", which would break future db tasks
      conn.execute(<<~SQL.squish)
        UPDATE ar_internal_metadata SET value = 'development', updated_at = NOW() WHERE key = 'environment'
      SQL

      sanitized_count = Maintenance::SanitizeImportedUsersService.call
      puts "  #{sanitized_count} users sanitized: Stripe and Google IDs, Devise tokens and devices to notify cleared,"
      puts "  non-admin emails anonymized, all passwords set to " \
           "\"#{Maintenance::SanitizeImportedUsersService::DEV_PASSWORD}\" (plans kept as-is)"

      puts "\n✅ Production database imported successfully into #{db_config.database}"
    rescue Maintenance::DumpProductionDatabaseService::DumpFailed => e
      abort(e.message)
    ensure
      # The dump holds unsanitized production data
      FileUtils.rm_f(dump_file)
    end
  end
end
