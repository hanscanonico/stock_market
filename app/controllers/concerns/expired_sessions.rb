# frozen_string_literal: true

# Devise words its message for an expired session before the language of the next page is known.
module ExpiredSessions
  private

  def alert = flash[:timedout] ? t("devise.failure.timeout") : super
end
