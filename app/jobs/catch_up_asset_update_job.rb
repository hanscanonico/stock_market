# frozen_string_literal: true

# Re-syncs the assets Yahoo published after the nightly run, so no request goes to an asset already up to date.
class CatchUpAssetUpdateJob < ApplicationJob
  queue_as :imports

  def perform(locale: I18n.default_locale.to_s)
    assets = behind_assets
    run = AssetSyncRun.start!(source: "catch_up", category: nil, only_synced: true, total_count: assets.size)
    Rails.logger.info "🚀 Enqueueing #{assets.size} catch-up asset update jobs (run: #{run.id})"

    ActiveJob.perform_all_later(assets.map do |asset|
      SingleAssetUpdateJob.new(asset.symbol, asset.name, asset.category, locale.to_s, run_id: run.id)
    end)
  end

  private

  # Stale assets are left to the nightly run: they are the dead symbols MarketDataQualityCheckJob reports.
  def behind_assets
    Asset.where(symbol: Asset.all_symbols_by_category.values.flatten)
         .recently_priced.behind_last_session.order(:symbol).to_a
  end
end
