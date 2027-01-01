# frozen_string_literal: true

class AiStockPicksController < ApplicationController
  def index
    @page = AiStockPicks::IndexPage.build
  end
end
