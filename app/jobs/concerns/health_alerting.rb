# frozen_string_literal: true

# The single alerting path for health-check jobs: an error log, plus Sentry when configured.
# SENTRY_DSN is optional in production, so the log line carries the extra context too.
module HealthAlerting
  private

  def alert(message, extra: {})
    line = "#{self.class.name}: #{message}"
    Rails.logger.error([line, extra.presence&.to_json].compact.join(" "))
    return unless Sentry.initialized?

    Sentry.capture_message(line, level: :error, **{ extra: extra.presence }.compact)
  end
end
