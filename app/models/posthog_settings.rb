# frozen_string_literal: true

# docker-compose passes unset variables as empty strings, so a blank value has to count as missing.
module PosthogSettings
  DEFAULT_HOST = "https://us.i.posthog.com"
  # The "Internal / Test users" cohort behind the project's test-account filter matches this person property.
  INTERNAL_USER_PROPERTY = "$internal_or_test_user"

  def self.internal_user?(user)
    user.admin?
  end

  # Never sets false: that would untag test accounts marked internal by hand in PostHog.
  def self.person_properties(user)
    internal_user?(user) ? { INTERNAL_USER_PROPERTY => true } : {}
  end

  def self.key
    ENV.fetch("POSTHOG_KEY", nil).presence
  end

  def self.host
    ENV.fetch("POSTHOG_HOST", nil).presence || DEFAULT_HOST
  end
end
