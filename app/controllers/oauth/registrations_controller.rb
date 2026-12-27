# frozen_string_literal: true

module Oauth
  # Lets an assistant without a metadata document of its own introduce itself (RFC 7591).
  class RegistrationsController < ActionController::API
    def create
      result = Assistants::RegistrationService.call(name: params[:client_name], redirect_uris: params[:redirect_uris])
      no_store
      if result.assistant
        render json: registration_of(result.assistant), status: :created
      else
        render json: { error: "invalid_redirect_uri", error_description: result.reason }, status: :bad_request
      end
    end

    private

    def registration_of(assistant)
      { client_id: assistant.uid, client_id_issued_at: assistant.created_at.to_i, client_name: assistant.name,
        redirect_uris: assistant.redirect_uri.split, grant_types: %w[authorization_code refresh_token],
        response_types: ["code"], token_endpoint_auth_method: "none", scope: assistant.scopes.to_s }
    end
  end
end
