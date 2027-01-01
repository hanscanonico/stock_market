# frozen_string_literal: true

class FedRateCyclesController < ApplicationController
  def index
    @page = FedRateCycles::IndexPage.build
  end
end
