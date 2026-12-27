# frozen_string_literal: true

class OvernightReturnsController < ApplicationController
  def index
    @page = OvernightReturns::IndexPage.build
  end
end
