# frozen_string_literal: true

class DatabasePrewarmJob < ApplicationJob
  queue_as :maintenance

  def perform
    # Orderings/ranges below mirror what the index page, the show/simulation
    # dropdowns, the category tabs, and the guest history default actually query.
    Asset.order(:symbol).load
    Asset.order(:name).load
    Asset::CATEGORIES.each { |category| Asset.by_type(category).load }
    Assets::Value.where(date: 1.year.ago.to_date..).load

    Rails.logger.info("[DatabasePrewarmJob] Pre-warm complete")
  end
end
