# frozen_string_literal: true

namespace :indicators do
  desc "Backfill indicator snapshots for every asset that has an active alert"
  task backfill_snapshots: :environment do
    asset_ids = IndicatorAlert.active.distinct.pluck(:asset_id)
    puts "Backfilling indicator snapshots for #{asset_ids.size} asset(s) with active alerts..."

    written = 0
    Asset.where(id: asset_ids).find_each do |asset|
      written += Indicators::SnapshotProjectionService.call(asset: asset)
      print "."
    end

    puts "\nDone. Wrote #{written} snapshot(s)."
  end
end
