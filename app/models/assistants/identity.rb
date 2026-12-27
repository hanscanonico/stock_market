# frozen_string_literal: true

module Assistants
  # Who an assistant says it is. Its +site+ vouches for that, and is nil for one that only registered itself.
  Identity = Data.define(:name, :site) do
    def self.of(application)
      return new(name: application.name, site: nil) unless application.client_id_metadata_materialized_at

      # Doorkeeper names it after both: "claude.ai: Claude".
      site = URI(application.uid).host
      new(name: application.name.delete_prefix("#{site}: "), site: site)
    end
  end
end
