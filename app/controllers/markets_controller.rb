# frozen_string_literal: true

class MarketsController < ApplicationController
  def index
    redirect_to market_path(Markets::YearPage.latest_year)
  end

  def show
    @page = Markets::YearPage.build(year: params[:year].to_i)
  end
end
