# frozen_string_literal: true

class DatabasePrewarmJob < ApplicationJob
  queue_as :default

  def perform
    # Index page (ordered by symbol) + show/simulation dropdowns (ordered by name)
    AllAsset.order(:symbol).load
    AllAsset.order(:name).load

    # Index page category filter tabs
    AllAsset::CATEGORIES.each { |category| AllAsset.by_type(category).load }

    # Concrete asset tables (covers Asset.find_by_symbol!)
    Asset.asset_classes.each { |klass| klass.all.load }

    # Guest default: 1 year of history (up from 30 days)
    AssetValue.where(date: 1.year.ago.to_date..).load

    Rails.logger.info("[DatabasePrewarmJob] Pre-warm complete")
  end
end
