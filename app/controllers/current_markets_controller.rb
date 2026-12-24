# frozen_string_literal: true

class CurrentMarketsController < ApplicationController
  def index
    @page = CurrentMarkets::IndexPage.build
  end
end
