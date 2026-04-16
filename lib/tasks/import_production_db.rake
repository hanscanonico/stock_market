# frozen_string_literal: true

namespace :db do
  desc "Import production database from Fly.io into local development"
  task import_production: :environment do
    dump_file = Rails.root.join("tmp/production_dump.sql")
    proxy_pid = nil

    puts "⚠️  This will DROP your local development database and replace it with production data."
    print "Are you sure? (y/N) "
    abort("Aborted.") unless $stdin.gets.strip.downcase == "y"

    begin
      # 1. Start Fly proxy in background
      puts "\n→ Starting Fly proxy to production database..."
      proxy_pid = spawn("fly proxy 15432:5432 -a vantageledger-db", out: File::NULL, err: File::NULL)
      sleep 5 # Give proxy time to establish connection

      # 2. Fetch production DATABASE_URL to extract credentials
      puts "→ Fetching production credentials..."
      db_url = `fly ssh console -a vantageledger -C "printenv DATABASE_URL"`.strip
      abort("Failed to fetch DATABASE_URL from production") if db_url.empty?
      uri = URI.parse(db_url)

      # 3. Dump production database
      puts "→ Dumping production database..."
      env = { "PGPASSWORD" => uri.password }
      system(env,
             "pg_dump",
             "-h", "localhost",
             "-p", "15432",
             "-U", uri.user,
             "--no-owner",
             "--no-acl",
             "-f", dump_file.to_s,
             exception: true)

      puts "  Dump saved to #{dump_file} (#{(File.size(dump_file) / 1024.0 / 1024.0).round(1)} MB)"

      # 4. Kill proxy (no longer needed)
      Process.kill("TERM", proxy_pid)
      Process.wait(proxy_pid)
      proxy_pid = nil

      # 5. Drop and recreate local database
      puts "→ Dropping and recreating local database..."
      ActiveRecord::Base.connection_handler.clear_all_connections!
      ActiveRecord::Base.establish_connection(adapter: "postgresql", database: "postgres", host: "localhost")
      ActiveRecord::Base.connection.execute(<<~SQL.squish)
        SELECT pg_terminate_backend(pid)
        FROM pg_stat_activity
        WHERE datname = 'stock_market_development' AND pid <> pg_backend_pid()
      SQL
      ENV["DISABLE_DATABASE_ENVIRONMENT_CHECK"] = "1"
      Rake::Task["db:drop"].invoke
      Rake::Task["db:create"].invoke

      # 6. Restore dump into local database
      db_config = ActiveRecord::Base.configurations.configs_for(env_name: "development", name: "primary")
      puts "→ Restoring dump into #{db_config.database}..."
      system("psql",
             "-h", db_config.host || "localhost",
             "-p", (db_config.configuration_hash[:port] || 5432).to_s,
             "-U", db_config.configuration_hash[:username] || ENV.fetch("USER", nil),
             "-d", db_config.database,
             "-f", dump_file.to_s,
             "-q",
             exception: true)

      puts "\n✅ Production database imported successfully into #{db_config.database}"
    ensure
      # Cleanup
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
