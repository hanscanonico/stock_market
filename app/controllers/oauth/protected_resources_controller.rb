# frozen_string_literal: true

module Oauth
  # Which server signs people in for /mcp (RFC 9728).
  class ProtectedResourcesController < ActionController::API
    def show
      render json: { resource: Rails.configuration.x.mcp_address, resource_name: "VantageLedger",
                     authorization_servers: [Doorkeeper.config.issuer],
                     scopes_supported: Doorkeeper.config.scopes.to_a, bearer_methods_supported: ["header"] }
    end
  end
end
