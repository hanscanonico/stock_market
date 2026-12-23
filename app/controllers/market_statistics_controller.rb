# frozen_string_literal: true

class MarketStatisticsController < ApplicationController
  def index
    @page = MarketStatistics::IndexPage.build
  end
end
