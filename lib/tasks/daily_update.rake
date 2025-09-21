# frozen_string_literal: true

namespace :data do
  desc "Trigger daily stock update job"
  task daily_update: :environment do
    puts "🚀 Triggering daily stock update job..."
    DailyStockUpdateJob.perform_later
    puts "✅ Daily stock update job queued successfully!"
  end
end
