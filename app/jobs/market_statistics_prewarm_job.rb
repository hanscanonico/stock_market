# frozen_string_literal: true

class MarketStatisticsPrewarmJob < ApplicationJob
  queue_as :maintenance

  # But for the sectors, at their live prices, the pictures take seconds to work out after a sync, then are cached.
  def perform = MarketStatistics::IndexPage.build.sections
end
