# frozen_string_literal: true

# First touch of a session, outside the consent gate: see docs/adr/0008-funnel-events.md.
module SignupAttribution
  extend ActiveSupport::Concern

  SESSION_KEY = :signup_source

  included do
    before_action :remember_signup_source
  end

  private

  def remember_signup_source
    return forget_signup_source if user_signed_in?
    return if session.key?(SESSION_KEY) || !(request.get? && request.format.html?)

    source = SignupSource.from_visit(params: request.query_parameters, referrer: request.referer,
                                     host: request.host, path: request.path)
    session[SESSION_KEY] = source.to_h if source
  end

  def signup_source = SignupSource.from_session(session[SESSION_KEY])

  def forget_signup_source
    session.delete(SESSION_KEY) if session.key?(SESSION_KEY)
  end
end
