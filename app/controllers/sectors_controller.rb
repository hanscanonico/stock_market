# frozen_string_literal: true

class SectorsController < ApplicationController
  def index
    @page = Sectors::IndexPage.build(period: params[:period])
  end
end
