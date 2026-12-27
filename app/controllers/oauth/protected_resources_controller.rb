# frozen_string_literal: true

module Oauth
  # Which server signs people in for /mcp (RFC 9728).
  class ProtectedResourcesController < ActionController::API
    def show
      issuer = Doorkeeper.config.issuer
      render json: { resource: "#{issuer}/mcp", resource_name: "VantageLedger", authorization_servers: [issuer],
                     scopes_supported: Doorkeeper.config.scopes.to_a, bearer_methods_supported: ["header"] }
    end
  end
end
