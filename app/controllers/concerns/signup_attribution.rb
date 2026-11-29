# frozen_string_literal: true

# Remembers where a visitor first came from, so the account they open later can name it.
module SignupAttribution
  extend ActiveSupport::Concern

  SESSION_KEY = :signup_source

  included do
    before_action :remember_signup_source
  end

  private

  def remember_signup_source
    return if user_signed_in? || session.key?(SESSION_KEY) || !(request.get? && request.format.html?)

    source = SignupSource.from_visit(params: request.query_parameters, referrer: request.referer,
                                     host: request.host, path: request.path)
    session[SESSION_KEY] = source.to_h if source
  end

  def signup_source = SignupSource.from_session(session[SESSION_KEY])

  def forget_signup_source = session.delete(SESSION_KEY)
end
