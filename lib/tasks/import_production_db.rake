# frozen_string_literal: true

require "socket"

namespace :db do
  desc "Import production database from Fly.io into local development (sanitized for dev use)"
  task import_production: :environment do
    dump_file = Rails.root.join("tmp/production_dump.pgdump")
    proxy_port = 15_432
    proxy_pid = nil

    port_open = lambda do |port|
      TCPSocket.new("localhost", port).close
      true
    rescue Errno::ECONNREFUSED, Errno::ETIMEDOUT
      false
    end

    puts "⚠️  This will DROP your local development database and replace it with production data."
    print "Are you sure? (y/N) "
    abort("Aborted.") unless $stdin.gets.strip.downcase == "y"

    begin
      # 1. Fetch production DATABASE_URL to extract credentials
      puts "\n→ Fetching production credentials..."
      db_url = `fly ssh console -a vantageledger -C "printenv DATABASE_URL"`.strip
      abort("Failed to fetch DATABASE_URL from production") if db_url.empty?
      uri = URI.parse(db_url)
      prod_db_name = uri.path.delete_prefix("/")

      # 2. Start Fly proxy in background and wait until it accepts connections
      abort("Port #{proxy_port} is already in use — is another fly proxy running?") if port_open.call(proxy_port)
      puts "→ Starting Fly proxy to production database..."
      proxy_pid = spawn("fly proxy #{proxy_port}:5432 -a vantageledger-db", out: File::NULL, err: File::NULL)
      deadline = Time.zone.now + 30
      until port_open.call(proxy_port)
        abort("Fly proxy exited unexpectedly — check `fly auth whoami`") if Process.waitpid(proxy_pid, Process::WNOHANG)
        abort("Fly proxy did not become ready within 30s") if Time.zone.now > deadline
        sleep 0.5
      end

      # 3. Dump production database (custom format: compressed, parallel-restorable)
      puts "→ Dumping production database (#{prod_db_name})..."
      system({ "PGPASSWORD" => uri.password },
             "pg_dump",
             "-h", "localhost",
             "-p", proxy_port.to_s,
             "-U", uri.user,
             "-d", prod_db_name,
             "--format=custom",
             "--no-owner",
             "--no-acl",
             "-f", dump_file.to_s,
             exception: true)

      puts "  Dump saved to #{dump_file} (#{(File.size(dump_file) / 1024.0 / 1024.0).round(1)} MB)"

      # 4. Kill proxy (no longer needed)
      Process.kill("TERM", proxy_pid)
      Process.wait(proxy_pid)
      proxy_pid = nil

      # 5. Drop and recreate only the primary dev database (leave cache/queue/cable untouched)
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

      # 6. Restore dump into local database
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

      # 7. Sanitize production-specific data for local development
      puts "→ Sanitizing production-specific data..."
      ActiveRecord::Base.establish_connection(db_config)
      conn = ActiveRecord::Base.connection

      # The restored metadata claims "production", which would break future db tasks
      conn.execute(<<~SQL.squish)
        UPDATE ar_internal_metadata SET value = 'development', updated_at = NOW() WHERE key = 'environment'
      SQL

      sanitized_count = Maintenance::SanitizeImportedUsersService.call
      puts "  #{sanitized_count} users sanitized: Stripe IDs and Devise tokens cleared, non-admin emails anonymized,"
      puts "  all passwords set to \"#{Maintenance::SanitizeImportedUsersService::DEV_PASSWORD}\" (plans kept as-is)"

      puts "\n✅ Production database imported successfully into #{db_config.database}"
    ensure
      # Always delete the dump — it contains unsanitized production data
      FileUtils.rm_f(dump_file)
      if proxy_pid
        begin
          Process.kill("TERM", proxy_pid)
          Process.wait(proxy_pid)
        rescue StandardError
          nil
        end
      end
    end
  end
end
