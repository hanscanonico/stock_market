# frozen_string_literal: true

# Where AI assistants connect. Each request stands alone and names its user by an access token (ADR 0035).
class McpController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods

  UNAUTHORIZED = -32_001

  before_action :require_token
  before_action :set_sentry_user
  around_action :switch_locale

  def handle
    status, headers, body = Assistant::Server.for(current_user, request: request).handle_request(request)
    response.headers.merge!(headers)
    render body: body.first, status: status, content_type: headers["Content-Type"]
  end

  private

  attr_reader :current_user

  def require_token
    @current_user = authenticate_with_http_token { |secret| AccessToken.authenticate(secret) }&.user
    return if @current_user

    response.headers["WWW-Authenticate"] = 'Bearer realm="VantageLedger"'
    render status: :unauthorized,
           json: { jsonrpc: "2.0", id: nil, error: { code: UNAUTHORIZED, message: I18n.t("assistant.unauthorized") } }
  end

  def set_sentry_user
    Sentry.set_user(id: current_user.id, plan: current_user.plan) if Sentry.initialized?
  end

  def switch_locale(&) = I18n.with_locale(current_user.locale || I18n.default_locale, &)
end
