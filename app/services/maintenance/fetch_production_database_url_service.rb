# frozen_string_literal: true

module Maintenance
  # Fetches the production DATABASE_URL via `fly ssh console` for the
  # production DB import (see lib/tasks/import_production_db.rake).
  #
  # The fly CLI mixes informational lines into stdout (e.g. "No machine
  # specified, using 1853de2c9d24e8 in region cdg"), so the URL must be
  # picked out of the output rather than taken verbatim.
  # Returns the URL string, or nil if the output contains none.
  class FetchProductionDatabaseUrlService
    APP_NAME = "vantageledger"

    def self.call
      new.call
    end

    def call
      fly_output.lines.map(&:strip).find do |line|
        line.start_with?("postgres://", "postgresql://")
      end
    end

    private

    def fly_output
      `fly ssh console -a #{APP_NAME} -C "printenv DATABASE_URL"`
    end
  end
end
