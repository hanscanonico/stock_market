# frozen_string_literal: true

namespace :db do
  desc "Load schema files for solid queue/cable/cache databases if they are empty"
  task setup_solid: :environment do
    schemas = {
      queue: Rails.root.join("db/queue_schema.rb"),
      cable: Rails.root.join("db/cable_schema.rb"),
      cache: Rails.root.join("db/cache_schema.rb")
    }

    schemas.each do |db_key, schema_path|
      next unless schema_path.exist?

      config = ActiveRecord::Base.configurations.find_db_config(db_key.to_s)
      next unless config

      ActiveRecord::Base.establish_connection(config)
      conn = ActiveRecord::Base.connection
      user_tables = conn.tables - %w[ar_internal_metadata schema_migrations]

      if user_tables.empty?
        puts "Loading #{schema_path.basename} into #{db_key} database..."
        load schema_path
        puts "Done loading #{db_key}."
      else
        puts "#{db_key} database already has tables (#{user_tables.join(', ')}), skipping."
      end
    end
  ensure
    begin
      ActiveRecord::Base.establish_connection(:primary)
    rescue StandardError
      nil
    end
  end
end
