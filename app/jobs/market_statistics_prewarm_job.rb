# frozen_string_literal: true

class MarketStatisticsPrewarmJob < ApplicationJob
  queue_as :maintenance

  # But for the sectors, at their live prices, the pictures take seconds to work out after a sync, then are cached.
  # So are the answers of the home page, whose first visitor of the day would wait for them.
  def perform
    MarketStatistics::IndexPage.build.sections
    I18n.available_locales.each { |locale| I18n.with_locale(locale) { Assets::HomePage.build.prepare } }
  end
end
