# frozen_string_literal: true

class NextYearsController < ApplicationController
  def index
    @page = NextYears::IndexPage.build
  end
end
