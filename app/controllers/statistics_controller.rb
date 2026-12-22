# frozen_string_literal: true

class StatisticsController < ApplicationController
  def index
    @page = Statistics::IndexPage.build
  end
end
