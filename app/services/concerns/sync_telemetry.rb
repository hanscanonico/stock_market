# frozen_string_literal: true

# Errors are reported and swallowed: telemetry must never fail a sync or trigger a re-import.
module SyncTelemetry
  private

  def best_effort(symbol)
    yield
  rescue StandardError => e
    Rails.logger.error("AssetSyncAttempt recording failed for #{symbol}: #{e.message}")
    Sentry.capture_exception(e, extra: { symbol: symbol }) if Sentry.initialized?
  end
end
