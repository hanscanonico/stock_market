# frozen_string_literal: true

# Shared reliability policy for the jobs that pull market data through the Python
# import scripts (SingleAssetUpdateJob, SingleAssetImportJob). Two guarantees:
#
#   * Transient provider/network failures — PythonScriptRunnerService::Error
#     covers both non-zero exits and timeouts — are retried with backoff instead
#     of skipping the asset until the next day's cron.
#   * Only one sync runs per asset at a time, shared across the scheduled update
#     and the manual admin import, so a fan-out and an ad-hoc retry can't
#     double-import the same symbol. Enforced by SolidQueue in production; a no-op
#     under the test/async adapters.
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

  # True when ActiveJob will not retry this job again — the error is not
  # retryable, or we're on the last configured attempt. Callers use it to escalate
  # (Sentry + operator toast) only once, instead of on every intermediate retry.
  def final_import_attempt?(error)
    RETRYABLE_IMPORT_ERRORS.none? { |klass| error.is_a?(klass) } || executions >= MAX_IMPORT_ATTEMPTS
  end

  # Record the terminal outcome of one asset sync into the durable ledger. Called
  # once per asset (on success or on the final failure), so the parent run's
  # tallies stay exact. Telemetry must never break the sync itself, so any error
  # here is reported and swallowed rather than propagated (which would trigger a
  # pointless re-import).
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

  # Announce that this asset's data changed so the derived-projection pipeline
  # (indicator snapshots) can rebuild. Written to the durable outbox rather than
  # enqueued directly so the signal survives even if the projection consumer is
  # down. Best-effort: a failure here never fails the sync.
  def emit_data_updated_event(asset)
    OutboxEvent.record_asset_data_updated!(asset)
  rescue StandardError => e
    report_telemetry_error(asset&.symbol, e)
  end
end
