# frozen_string_literal: true

# docker-compose passes unset variables as empty strings, so a blank value has to count as missing.
module PosthogSettings
  DEFAULT_HOST = "https://us.i.posthog.com"

  def self.key
    ENV.fetch("POSTHOG_KEY", nil).presence
  end

  def self.host
    ENV.fetch("POSTHOG_HOST", nil).presence || DEFAULT_HOST
  end
end
