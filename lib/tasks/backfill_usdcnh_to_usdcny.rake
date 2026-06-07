# frozen_string_literal: true

namespace :backfill do
  desc "Swap USDCNH=X (offshore CNH, no yfinance history) to USDCNY=X (onshore CNY, full history)"
  task usdcnh_to_usdcny: :environment do
    asset = Asset.find_by(symbol: "USDCNH=X")

    if asset.nil?
      puts "No asset found with symbol USDCNH=X — nothing to do."
      next
    end

    puts "Found asset ##{asset.id}: #{asset.name} (#{asset.symbol})"

    Asset.transaction do
      asset.update!(symbol: "USDCNY=X")
      asset.assetable.update!(quote_currency: "CNY") if asset.assetable.respond_to?(:quote_currency)
    end

    puts "Done. Symbol updated to USDCNY=X, quote_currency updated to CNY."
    puts "Run SingleAssetUpdateJob for USDCNY=X to backfill historical price data."
  end
end
