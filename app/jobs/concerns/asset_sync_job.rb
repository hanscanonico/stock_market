# frozen_string_literal: true

# Retries price-source fetch failures with backoff and allows one sync per asset across scheduled and admin
# imports (SolidQueue-enforced; a no-op under test/async). See docs/adr/0001-market-data-freshness.md.
module AssetSyncJob
  extend ActiveSupport::Concern

  RETRYABLE_IMPORT_ERRORS = [PriceSources::FetchError].freeze
  MAX_IMPORT_ATTEMPTS = 3
  # Must exceed a sync's slowest path or the per-asset semaphore expires mid-import: two fetches (a re-read,
  # then a full history), each up to two requests of PriceSources::ImpersonatedHttpService::TIMEOUT.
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

  # Final on the first attempt, and a data problem rather than a bug (ADR 0001).
  def no_data?(error)
    error.is_a?(PriceSources::NoDataError)
  end

  def report_final_failure(symbol, category, error)
    return if no_data?(error) || !Sentry.initialized?

    Sentry.capture_exception(error, extra: { symbol: symbol, category: category, attempt: executions })
  end

  def record_sync_success(asset, run_id: nil)
    Assets::RecordSyncSuccessService.call(asset, attempt_number: executions, run_id: run_id,
                                                 price_source: price_source_name(asset.symbol))
  end

  def record_sync_failure(symbol, category, error, run_id: nil)
    Assets::RecordSyncFailureService.call(symbol, category, error, attempt_number: executions, run_id: run_id,
                                                                   price_source: price_source_name(symbol))
  end

  def price_source_name(symbol)
    Assets::SyncService.price_source.name_for(symbol)
  end
end
