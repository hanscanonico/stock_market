# frozen_string_literal: true

# Nightly re-run of every active saved screener after the market-data sync.
# Identical screens are grouped by scan fingerprint so ten users saving the
# same condition cost one scan. Each screener's diff + snapshot upsert +
# last_run_at stamp commit in one transaction, so a retried run skips
# screeners already stamped today and nobody is emailed twice.
class EvaluateSavedScreenersJob < ApplicationJob
  queue_as :maintenance

  def perform
    new_matches_by_user = Hash.new { |h, k| h[k] = [] }

    runnable_screeners.group_by(&:scan_fingerprint).each_value do |screeners|
      results = scan(screeners.first)
      next if results.nil?

      screeners.each { |screener| record_run(screener, results, new_matches_by_user) }
    end

    new_matches_by_user.each do |user, entries|
      SavedScreenerMailer.new_matches(user, entries).deliver_later
    end
  end

  private

  def runnable_screeners
    scope = SavedScreener.active.includes(:user)
    scope.where(last_run_at: nil).or(scope.where(last_run_at: ...Time.current.beginning_of_day))
  end

  def scan(screener)
    Indicators::ScreenerScanService.call(criteria: screener, asset_scope: asset_scope_for(screener))
  rescue StandardError => e
    Rails.logger.error("EvaluateSavedScreenersJob: scan failed for SavedScreener##{screener.id}: #{e.message}")
    Sentry.capture_exception(e, extra: { saved_screener_id: screener.id }) if Sentry.initialized?
    nil
  end

  def asset_scope_for(screener)
    scope = Asset.where(asset_values_count: 2..)
    scope = scope.by_type(screener.category) unless screener.category == "all"
    scope
  end

  def record_run(screener, results, new_matches_by_user)
    today = Date.current
    new_entries = []

    screener.transaction do
      new_entries = diff_new_entries(screener, results, today)
      upsert_matches(screener, results, today)
      # Bookkeeping stamp — must not be blocked by condition validations
      # (e.g. an indicator later removed from the registry).
      screener.update_columns(last_run_at: Time.current, last_match_count: results.size)
    end

    return unless screener.notify? && screener.user.pro? && new_entries.any?

    new_matches_by_user[screener.user] << { screener: screener, matches: new_entries }
  rescue StandardError => e
    Rails.logger.error("EvaluateSavedScreenersJob: SavedScreener##{screener.id} failed: #{e.message}")
    Sentry.capture_exception(e, extra: { saved_screener_id: screener.id }) if Sentry.initialized?
  end

  def diff_new_entries(screener, results, today)
    existing = screener.matches.where(asset_id: results.map { |r| r[:asset].id }).index_by(&:asset_id)
    results.select do |result|
      match = existing[result[:asset].id]
      match.nil? || match.last_matched_on <= today - SavedScreener::RENOTIFY_COOLDOWN
    end
  end

  def upsert_matches(screener, results, today)
    rows = results.map do |result|
      { saved_screener_id: screener.id, asset_id: result[:asset].id,
        first_matched_on: today, last_matched_on: today }
    end
    return if rows.empty?

    SavedScreenerMatch.upsert_all(rows, unique_by: %i[saved_screener_id asset_id],
                                        update_only: %i[last_matched_on])
  end
end
