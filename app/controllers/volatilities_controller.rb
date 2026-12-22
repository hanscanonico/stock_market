# frozen_string_literal: true

class VolatilitiesController < ApplicationController
  def index
    @page = Volatilities::IndexPage.build
  end
end
