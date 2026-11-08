# frozen_string_literal: true

# Pages on the nightly sync (docs/adr/0001-market-data-freshness.md) instead of leaving stalled, missing
# or failing runs to the /admin/sync_runs dashboard.
class MarketDataFreshnessCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  # A day plus slack, so a category not yet re-synced tonight still counts its run from the night before.
  FRESHNESS_WINDOW = 26.hours
  FAILURE_LOOKBACK = 24.hours
  FAILURE_SHARE_THRESHOLD = 0.2

  def perform
    problems = [stalled_problem, missing_problem, failing_problem, failing_source_problem].compact
    alert(problems.join("; ")) if problems.any?
  end

  private

  # Nothing ever closes a stalled run, so older ones would sit in every alert and defeat Sentry's grouping.
  def stalled_problem
    stalled = AssetSyncRun.stalled.where(created_at: FRESHNESS_WINDOW.ago..).order(:id)
                          .map { |run| "##{run.id} (#{run.category || 'all'})" }
    "stalled runs #{stalled.join(', ')}" if stalled.any?
  end

  def missing_problem
    fresh = AssetSyncRun.scheduled.completed_since(FRESHNESS_WINDOW.ago).distinct.pluck(:category)
    missing = Asset::CATEGORIES - fresh
    "no completed scheduled run in #{FRESHNESS_WINDOW.inspect} for #{missing.join(', ')}" if missing.any?
  end

  def failing_problem
    failing = AssetSyncRun.scheduled.completed_since(FAILURE_LOOKBACK.ago).order(:id)
                          .select { |run| run.failure_share > FAILURE_SHARE_THRESHOLD }
                          .map { |run| "##{run.id} (#{run.category}, #{(run.failure_share * 100).round}% failed)" }
    "failing runs #{failing.join(', ')}" if failing.any?
  end

  # A source serving a share of the assets can fail outright without any run crossing the threshold.
  def failing_source_problem
    attempts = AssetSyncAttempt.where(run: AssetSyncRun.scheduled.completed_since(FAILURE_LOOKBACK.ago))
    failing = attempts.tallies_by_price_source.filter_map do |source, tally|
      next unless tally[:failed].fdiv(tally[:total]) > FAILURE_SHARE_THRESHOLD

      "#{source} (#{tally[:failed]} of #{tally[:total]} failed)"
    end
    "failing price sources #{failing.join(', ')}" if failing.any?
  end
end
