# frozen_string_literal: true

namespace :stocks do
  desc "Backfill cached price fields for all stocks"
  task backfill_cache: :environment do
    puts "Backfilling cached price fields for all stocks..."

    Stock.find_each do |stock|
      StockCacheUpdater.call(stock)
      print "."
    end

    puts "\nDone! Updated #{Stock.count} stocks."
  end
end
