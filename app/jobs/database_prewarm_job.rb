# frozen_string_literal: true

class DatabasePrewarmJob < ApplicationJob
  queue_as :maintenance

  def perform
    # Orderings/ranges below mirror what the index page, the show/simulation
    # dropdowns, the category tabs, and the guest history default actually query.
    # Everything is aggregated or plucked so the scans warm Postgres' buffer cache
    # without materialising ~200k ActiveRecord objects on a 1GB machine.
    asset_count = Asset.order(:symbol).pluck(:id).size
    Asset.order(:name).pluck(:id)
    Asset::CATEGORIES.each { |category| Asset.by_type(category).pluck(:id) }
    # Summing a non-indexed column forces the heap pages in, not just the index.
    value_count, = Assets::Value.where(date: 1.year.ago.to_date..).pick(Arel.sql("count(*), sum(close)"))

    Rails.logger.info(
      "[DatabasePrewarmJob] Pre-warm complete (#{asset_count} assets, #{value_count.to_i} recent values)"
    )
  end
end
