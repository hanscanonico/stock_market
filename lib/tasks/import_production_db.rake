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
      development = ActiveRecord::Base.configurations.configs_for(env_name: "development", name: "primary")
      config = development.configuration_hash
      puts "→ Restoring the dump beside #{config[:database]}..."
      Maintenance::ReplaceDatabaseService.call(config: config, dump_file: dump_file) do |imported|
        puts "→ Sanitizing production-specific data..."
        ActiveRecord::Base.establish_connection(config.merge(database: imported))

        # The restored metadata claims "production", which would break future db tasks
        ActiveRecord::Base.connection.execute(<<~SQL.squish)
          UPDATE ar_internal_metadata SET value = 'development', updated_at = NOW() WHERE key = 'environment'
        SQL

        sanitized_count = Maintenance::SanitizeImportedUsersService.call
        puts "  #{sanitized_count} users sanitized: Stripe and Google IDs, Devise tokens and devices to notify cleared,"
        puts "  non-admin emails anonymized, all passwords set to " \
             "\"#{Maintenance::SanitizeImportedUsersService::DEV_PASSWORD}\" (plans kept as-is)"
        ActiveRecord::Base.connection_handler.clear_all_connections!
      end

      puts "\n✅ Production database imported successfully into #{config[:database]}"
    rescue Maintenance::DumpProductionDatabaseService::DumpFailed,
           Maintenance::ReplaceDatabaseService::RestoreFailed => e
      abort(e.message)
    ensure
      # The dump holds unsanitized production data
      FileUtils.rm_f(dump_file)
    end
  end
end
