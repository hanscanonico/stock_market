# frozen_string_literal: true

class DatabasePrewarmJob < ApplicationJob
  queue_as :default

  def perform
    # Index page (ordered by symbol) + show/simulation dropdowns (ordered by name)
    Assets::All.order(:symbol).load
    Assets::All.order(:name).load

    # Index page category filter tabs
    Assets::All::CATEGORIES.each { |category| Assets::All.by_type(category).load }

    # Concrete asset tables (covers Assets::Base.find_by_symbol!)
    Assets::Base.asset_classes.each { |klass| klass.all.load }

    # Guest default: 1 year of history (up from 30 days)
    Assets::Value.where(date: 1.year.ago.to_date..).load

    Rails.logger.info("[DatabasePrewarmJob] Pre-warm complete")
  end
end
