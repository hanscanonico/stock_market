# frozen_string_literal: true

class PerformersController < ApplicationController
  def index
    @page = Performers::IndexPage.build
  end
end
