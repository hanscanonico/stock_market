# frozen_string_literal: true

namespace :data do
  desc "Re-fetch and replace the full price history of every configured asset (CATEGORY= limits it to one)"
  task refresh_history: :environment do
    category = ENV.fetch("CATEGORY", nil).presence
    DailyAssetUpdateJob.perform_later(category: category, source: "admin", full_history: true)
    puts "Queued a full-history refresh of #{category || 'every category'}; follow it on /admin/sync_runs"
  end
end
