# frozen_string_literal: true

# Bars stored with four decimals keep them until their history is read again (docs/adr/0009). The jobs start once
# the deploy is over, as the app still running rounds the old way, and one at a time to spare the server.
class RereadHistoriesOfSmallPrices < ActiveRecord::Migration[8.1]
  FIRST_WAIT = 30.minutes
  INTERVAL = 20.seconds

  def up
    return unless Rails.env.production?

    symbols = Asset.where(id: Assets::Value.where(close: ...1).select(:asset_id)).pluck(:symbol).to_set
    entries = Asset.all_defined_symbols.select { |entry| symbols.include?(entry[:symbol]) }
    entries.each_with_index do |entry, i|
      AssetSyncJob.set(wait: FIRST_WAIT + (i * INTERVAL))
                  .perform_later(*entry.values_at(:symbol, :name, :category), history: :full)
    end
    say "queued #{entries.size} histories"
  end

  def down; end
end
