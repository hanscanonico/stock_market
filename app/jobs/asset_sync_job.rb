# frozen_string_literal: true

# Retries price-source fetch failures with backoff and allows one sync per asset across scheduled and admin
# imports (SolidQueue-enforced; a no-op under test/async). See docs/adr/0001-market-data-freshness.md.
class AssetSyncJob < ApplicationJob
  RETRYABLE_IMPORT_ERRORS = [PriceSources::FetchError].freeze
  MAX_IMPORT_ATTEMPTS = 3
  # Must exceed a sync's slowest path or the per-asset semaphore expires mid-import: two fetches (a re-read,
  # then a full history), each up to two requests of PriceSources::ImpersonatedHttpService::TIMEOUT.
  CONCURRENCY_DURATION = 10.minutes

  queue_as :imports

  retry_on(*RETRYABLE_IMPORT_ERRORS, wait: :polynomially_longer, attempts: MAX_IMPORT_ATTEMPTS)

  limits_concurrency(key: ->(symbol, *) { symbol }, group: "asset_sync", duration: CONCURRENCY_DURATION)

  def perform(symbol, name, category, locale = I18n.default_locale, run_id: nil, history: :reread, announce: false)
    outcome = { symbol: symbol, name: name, category: category, run_id: run_id }
    I18n.with_locale(locale) do
      asset = Assets::SyncService.call(symbol: symbol, name: name, category: category, history: history)
      Assets::SyncOutcomeService.call(**outcome, asset: asset, attempt_number: executions, announce: announce)
    rescue StandardError => e
      Rails.logger.error "❌ AssetSyncJob failed for #{symbol} (attempt #{executions}): #{e.message}"
      raise unless final_attempt?(e)

      Assets::SyncOutcomeService.call(**outcome, error: e, attempt_number: executions)
      raise unless e.is_a?(PriceSources::NoDataError)
    end
  end

  private

  def final_attempt?(error)
    RETRYABLE_IMPORT_ERRORS.none? { |klass| error.is_a?(klass) } || executions >= MAX_IMPORT_ATTEMPTS
  end
end
