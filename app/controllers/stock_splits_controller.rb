# frozen_string_literal: true

class StockSplitsController < ApplicationController
  def index
    @page = StockSplits::IndexPage.build
  end
end
