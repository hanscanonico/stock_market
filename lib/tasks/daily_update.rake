# frozen_string_literal: true

namespace :data do
  desc "Trigger daily asset update job"
  task daily_update: :environment do
    puts "🚀 Triggering daily asset update job..."
    DailyAssetUpdateJob.perform_later
    puts "✅ Daily asset update job queued successfully!"
  end
end
