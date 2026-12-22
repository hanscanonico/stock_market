# frozen_string_literal: true

class BearMarketsController < ApplicationController
  def index
    @page = BearMarkets::IndexPage.build
  end
end
