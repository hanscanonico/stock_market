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

  def record_sync_success(asset, run_id: nil)
    Assets::RecordSyncSuccessService.call(asset, attempt_number: executions, run_id: run_id)
  end

  def record_sync_failure(symbol, category, error, run_id: nil)
    Assets::RecordSyncFailureService.call(symbol, category, error, attempt_number: executions, run_id: run_id)
  end
end
