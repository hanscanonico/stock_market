# frozen_string_literal: true

class YearlyFallsController < ApplicationController
  def index
    @page = YearlyFalls::IndexPage.build
  end
end
