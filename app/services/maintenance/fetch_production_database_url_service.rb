# frozen_string_literal: true

module Maintenance
  # The fly CLI mixes informational lines into stdout, so the URL is picked out of the output.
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
