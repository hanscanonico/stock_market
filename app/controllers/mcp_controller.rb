# frozen_string_literal: true

# Where AI assistants connect. Each request stands alone and names its user by an access token (ADR 0035).
class McpController < ActionController::API
  UNAUTHORIZED = -32_001

  before_action :require_token
  before_action :set_sentry_user
  around_action :switch_locale

  def handle
    server = Assistant::Server.transport_for(current_user, assistant_name: assistant_name, request: request)
    status, headers, body = server.handle_request(request)
    response.headers.merge!(headers)
    render body: body.first, status: status, content_type: headers["Content-Type"]
  end

  private

  attr_reader :current_user, :assistant_name

  def require_token
    @current_user, @assistant_name = holder_of_access_token || holder_of_connection
    return if @current_user

    response.headers["WWW-Authenticate"] = challenge
    render status: :unauthorized,
           json: { jsonrpc: "2.0", id: nil, error: { code: UNAUTHORIZED, message: I18n.t("assistant.unauthorized") } }
  end

  # A random OAuth token can start like one of ours.
  def holder_of_access_token
    token = AccessToken.authenticate(bearer) if bearer&.start_with?(AccessToken::PREFIX)
    [token.user, token.name] if token
  end

  def holder_of_connection
    token = Doorkeeper::OAuth::Token.authenticate(request, :from_bearer_authorization)
    return unless token&.acceptable?(Doorkeeper.config.default_scopes)

    [User.find_by(id: token.resource_owner_id), token.application.name]
  end

  def bearer = request.authorization.to_s[/\ABearer +(\S+)\z/i, 1]

  # Tells the assistant where its user signs in (RFC 9728).
  def challenge
    parts = { realm: "VantageLedger", resource_metadata: oauth_protected_resource_url,
              scope: Doorkeeper.config.default_scopes }
    parts[:error] = "invalid_token" if bearer
    "Bearer #{parts.map { |name, value| %(#{name}="#{value}") }.join(', ')}"
  end

  def set_sentry_user
    Sentry.set_user(id: current_user.id, plan: current_user.plan) if Sentry.initialized?
  end

  def switch_locale(&) = I18n.with_locale(current_user.locale || I18n.default_locale, &)
end
