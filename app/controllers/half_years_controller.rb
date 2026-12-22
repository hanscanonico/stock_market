# frozen_string_literal: true

class HalfYearsController < ApplicationController
  def index
    @page = HalfYears::IndexPage.build
  end
end
