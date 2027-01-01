# frozen_string_literal: true

class IposController < ApplicationController
  def index
    @page = Ipos::IndexPage.build(stock: params[:stock], sort: params[:sort])
  end
end
