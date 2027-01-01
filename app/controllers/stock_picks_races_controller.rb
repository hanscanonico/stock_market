# frozen_string_literal: true

class StockPicksRacesController < ApplicationController
  def index
    @page = StockPicksRaces::ShowPage.build
    render :show, formats: :html
  end

  def show
    year = params[:year].to_i
    raise ActiveRecord::RecordNotFound unless StockPicksRaces.race?(year)

    @page = StockPicksRaces::ShowPage.build(year: year)
  end
end
