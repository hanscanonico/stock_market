# frozen_string_literal: true

class MarketDatesController < ApplicationController
  def index
    @page = MarketDates::IndexPage.build
  end
end
