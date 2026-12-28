# frozen_string_literal: true

# docker-compose passes unset variables as empty strings, so a blank value has to count as missing.
module PosthogSettings
  DEFAULT_HOST = "https://us.i.posthog.com"
  # The "Internal / Test users" cohort behind the project's test-account filter matches this person property.
  INTERNAL_USER_PROPERTY = "$internal_or_test_user"

  def self.internal_user?(user)
    user.admin? || user.internal?
  end

  # PostHog titles a person with "name"; an email there would be personal data it has no need for.
  def self.person_properties(user)
    internal = internal_user?(user)
    { INTERNAL_USER_PROPERTY => internal, "name" => "#{internal ? 'Internal' : 'User'} #{user.id}" }
  end

  def self.key
    ENV.fetch("POSTHOG_KEY", nil).presence
  end

  def self.host
    ENV.fetch("POSTHOG_HOST", nil).presence || DEFAULT_HOST
  end

  # https://posthog.com/docs/advanced/content-security-policy
  def self.browser_hosts = key ? [host[%r{\Ahttps?://[^/;\s]+}], "https://*.posthog.com"].compact : []
end
