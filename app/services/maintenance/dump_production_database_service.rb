# frozen_string_literal: true

module Maintenance
  class DumpProductionDatabaseService
    class DumpFailed < StandardError; end

    REMOTE_DUMP = "cd ~/Documents/stock_market && docker compose exec -T db " \
                  "pg_dump -U vantageledger --format=custom --no-owner --no-acl vantageledger"

    def self.call(dump_file:, host: ENV.fetch("PROD_SSH", "mini-pc@192.168.1.37"))
      new(dump_file:, host:).call
    end

    def initialize(dump_file:, host:)
      @dump_file = dump_file
      @host = host
    end

    def call
      dumped = system("ssh", "-o", "ConnectTimeout=10", @host, REMOTE_DUMP, out: @dump_file.to_s)
      raise DumpFailed, "pg_dump over ssh failed — check `ssh #{@host}`" unless dumped && File.size?(@dump_file)

      File.size(@dump_file)
    end
  end
end
