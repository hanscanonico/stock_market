# frozen_string_literal: true

class DatabasePrewarmJob < ApplicationJob
  queue_as :maintenance

  def perform
    # Index page (ordered by symbol) + show/simulation dropdowns (ordered by name)
    Asset.order(:symbol).load
    Asset.order(:name).load

    # Index page category filter tabs
    Asset::CATEGORIES.each { |category| Asset.by_type(category).load }

    # Guest default: 1 year of history (up from 30 days)
    Assets::Value.where(date: 1.year.ago.to_date..).load

    Rails.logger.info("[DatabasePrewarmJob] Pre-warm complete")
  end
end
