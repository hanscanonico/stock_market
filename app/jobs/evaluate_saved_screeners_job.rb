# frozen_string_literal: true

# Identical screens share one scan by fingerprint. Diff, snapshot and last_run_at commit together,
# so a retry skips screeners already stamped today and nobody is emailed twice.
class EvaluateSavedScreenersJob < ApplicationJob
  queue_as :maintenance

  def perform
    new_matches_by_user = Hash.new { |h, k| h[k] = [] }

    runnable_screeners.group_by(&:scan_fingerprint).each_value do |screeners|
      results = scan(screeners)
      next unless results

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

  # A screen that can't be read stays unstamped, its matches kept, so the next run tries it again.
  def scan(screeners)
    Indicators::ScreenerScanService.call(criteria: screeners.first, asset_scope: screeners.first.asset_scope).matches
  rescue Indicators::ScreenerScanService::UnreadableCriteriaError => e
    ids = screeners.map(&:id)
    Rails.logger.error("EvaluateSavedScreenersJob: SavedScreener #{ids.join(', ')} failed: #{e.message}")
    Sentry.capture_exception(e, extra: { saved_screener_ids: ids }) if Sentry.initialized?
    nil
  end

  def record_run(screener, results, new_matches_by_user)
    new_entries = []

    screener.transaction do
      new_entries = diff_new_entries(screener, results)
      upsert_matches(screener, results)
      # Bookkeeping stamp — must not be blocked by condition validations
      # (e.g. an indicator later removed from the registry).
      screener.update_columns(last_run_at: Time.current, last_match_count: results.size,
                              last_matched_asset_ids: results.pluck(:asset).sort_by(&:symbol).map(&:id))
    end

    return unless screener.notify? && Entitlement.notify_saved_screener?(screener.user) && new_entries.any?

    new_matches_by_user[screener.user] << { screener: screener, matches: new_entries }
  rescue StandardError => e
    Rails.logger.error("EvaluateSavedScreenersJob: SavedScreener##{screener.id} failed: #{e.message}")
    Sentry.capture_exception(e, extra: { saved_screener_id: screener.id }) if Sentry.initialized?
  end

  def diff_new_entries(screener, results)
    existing = screener.matches.where(asset_id: results.map { |r| r[:asset].id }).index_by(&:asset_id)
    results.select do |result|
      match = existing[result[:asset].id]
      match.nil? || match.last_matched_on <= result[:bar_date] - SavedScreener::RENOTIFY_COOLDOWN
    end
  end

  def upsert_matches(screener, results)
    rows = results.map do |result|
      { saved_screener_id: screener.id, asset_id: result[:asset].id,
        first_matched_on: result[:bar_date], last_matched_on: result[:bar_date] }
    end
    return if rows.empty?

    SavedScreenerMatch.upsert_all(rows, unique_by: %i[saved_screener_id asset_id],
                                        update_only: %i[last_matched_on])
  end
end
