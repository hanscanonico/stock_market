# frozen_string_literal: true

namespace :assets do
  desc "Backfill cached price fields for all assets"
  task backfill_cache: :environment do
    puts "Backfilling cached price fields for all assets..."

    total_count = 0
    Assets::Base.asset_classes.each do |asset_class|
      asset_class.find_each do |asset|
        Assets::CacheUpdaterService.call(asset)
        print "."
        total_count += 1
      end
    end

    puts "\nDone! Updated #{total_count} assets."
  end
end
