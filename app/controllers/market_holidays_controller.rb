# frozen_string_literal: true

class MarketHolidaysController < ApplicationController
  def index
    @page = MarketHolidays::IndexPage.build
  end
end
