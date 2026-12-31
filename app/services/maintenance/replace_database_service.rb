# frozen_string_literal: true

module Maintenance
  # Restores a dump beside the database it replaces, under the name given to the block, which cleans it before the two
  # change names. An import that fails drops what it restored; one that is killed leaves that to the next.
  class ReplaceDatabaseService
    class RestoreFailed < StandardError; end

    def self.call(config:, dump_file:, &)
      new(config: config, dump_file: dump_file).call(&)
    end

    def initialize(config:, dump_file:)
      @config = config
      @dump_file = dump_file
      @replaced = config.fetch(:database)
      @imported = "#{@replaced}_import"
      @old = "#{@replaced}_old"
    end

    def call
      drop(@imported)
      server.exec("CREATE DATABASE #{quoted(@imported)}")
      restore
      yield @imported
      swap
      drop(@old)
    ensure
      drop(@imported)
      server.close
    end

    private

    def server
      @server ||= PG.connect(dbname: "postgres", host: @config[:host], port: @config[:port], user: @config[:username],
                             password: @config[:password]).tap { |connection| connection.set_notice_processor { nil } }
    end

    def restore
      settings = { "PGHOST" => @config[:host], "PGPORT" => @config[:port], "PGUSER" => @config[:username],
                   "PGPASSWORD" => @config[:password] }.compact_blank.transform_values(&:to_s)
      restored = system(settings, "pg_restore", "--dbname", @imported, "--no-owner", "--no-acl", "--jobs=4",
                        @dump_file.to_s)
      raise RestoreFailed, "pg_restore failed: #{@replaced} is as it was" unless restored
    end

    # Both names change or neither does. A database that somebody uses can't be renamed.
    def swap
      drop(@old)
      server.transaction do
        [@replaced, @imported].each { |name| disconnect(name) }
        rename(@replaced, @old) if exists?(@replaced)
        rename(@imported, @replaced)
      end
    end

    def rename(from, to) = server.exec("ALTER DATABASE #{quoted(from)} RENAME TO #{quoted(to)}")
    def exists?(name) = server.exec_params("SELECT 1 FROM pg_database WHERE datname = $1", [name]).any?
    def drop(name) = server.exec("DROP DATABASE IF EXISTS #{quoted(name)} WITH (FORCE)")

    def disconnect(name)
      server.exec_params("SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = $1", [name])
    end

    def quoted(name) = PG::Connection.quote_ident(name)
  end
end
