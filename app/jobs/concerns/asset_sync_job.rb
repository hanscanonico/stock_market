# frozen_string_literal: true

# Retries Python import failures with backoff and allows one sync per asset across scheduled and admin
# imports (SolidQueue-enforced; a no-op under test/async). See docs/adr/0001-market-data-freshness.md.
module AssetSyncJob
  extend ActiveSupport::Concern

  RETRYABLE_IMPORT_ERRORS = [Assets::PythonScriptRunnerService::Error].freeze
  MAX_IMPORT_ATTEMPTS = 3
  # Must exceed Assets::UpdateService::FULL_IMPORT_TIMEOUT (300s) so the per-asset
  # semaphore never expires while a slow full import is still running.
  CONCURRENCY_DURATION = 10.minutes

  included do
    retry_on(*RETRYABLE_IMPORT_ERRORS, wait: :polynomially_longer, attempts: MAX_IMPORT_ATTEMPTS)

    limits_concurrency(key: ->(symbol, *) { symbol }, group: "asset_sync", duration: CONCURRENCY_DURATION)
  end

  private

  # Callers escalate (Sentry + operator toast) only when ActiveJob will not retry
  # again, instead of on every intermediate attempt.
  def final_import_attempt?(error)
    RETRYABLE_IMPORT_ERRORS.none? { |klass| error.is_a?(klass) } || executions >= MAX_IMPORT_ATTEMPTS
  end

  def report_final_failure(symbol, category, error)
    return unless Sentry.initialized?

    Sentry.capture_exception(error, extra: { symbol: symbol, category: category, attempt: executions })
  end

  # Once per asset (success or final failure) so run tallies stay exact. Errors are reported and
  # swallowed: telemetry must never trigger a re-import.
  def record_sync_success(asset, run_id: nil)
    AssetSyncAttempt.create!(
      asset_sync_run_id: run_id, asset: asset, symbol: asset.symbol, category: asset.category,
      status: "succeeded", attempt_number: executions, data_through: asset.asset_values.maximum(:date)
    )
    AssetSyncRun.find(run_id).record_outcome!(succeeded: true) if run_id
  rescue StandardError => e
    report_telemetry_error(asset&.symbol, e)
  end

  def record_sync_failure(symbol, category, error, run_id: nil)
    AssetSyncAttempt.create!(
      asset_sync_run_id: run_id, asset: Asset.find_by_symbol(symbol), symbol: symbol, category: category,
      status: "failed", attempt_number: executions,
      error_class: error.class.name, error_message: error.message.to_s.truncate(1000)
    )
    AssetSyncRun.find(run_id).record_outcome!(succeeded: false) if run_id
  rescue StandardError => e
    report_telemetry_error(symbol, e)
  end

  def report_telemetry_error(symbol, error)
    Rails.logger.error("AssetSyncAttempt recording failed for #{symbol}: #{error.message}")
    Sentry.capture_exception(error, extra: { symbol: symbol }) if Sentry.initialized?
  end

  # An outbox write rather than a direct enqueue, so the indicator-snapshot
  # rebuild signal survives a down consumer. Best-effort: never fails the sync.
  def emit_data_updated_event(asset)
    OutboxEvent.record_asset_data_updated!(asset)
  rescue StandardError => e
    report_telemetry_error(asset&.symbol, e)
  end
end
