# frozen_string_literal: true

class DatabasePrewarmJob < ApplicationJob
  queue_as :maintenance

  def perform
    # Mirrors the index, dropdown, category-tab and guest-history queries; plucks so the buffer cache warms
    # without materialising ~200k records on a 1GB machine.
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
