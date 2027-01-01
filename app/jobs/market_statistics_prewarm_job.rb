# frozen_string_literal: true

class MarketStatisticsPrewarmJob < ApplicationJob
  queue_as :maintenance

  # But for the sectors, at their live prices, the pictures take seconds to work out after a sync, then are cached.
  # So are the answers of the home page, whose first visitor of the day would wait for them, and the ready pairs.
  def perform
    # Each language draws the index of its own market.
    I18n.available_locales.each { |locale| I18n.with_locale(locale) { prepare } }
    MarketEvents::IndexPage.build.prepare
    ThenAndNow::ReadyPair::ALL.each { |ready| ThenAndNow::ShowPage.new(ready: ready).prepare }
    Ipos::AgesService.call
  end

  private

  def prepare
    MarketStatistics::IndexPage.build.sections
    Assets::HomePage.build.prepare
  end
end
