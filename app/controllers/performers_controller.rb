# frozen_string_literal: true

class PerformersController < ApplicationController
  def index
    @page = Performers::IndexPage.build
  end

  def show
    year = params[:year].to_i
    return redirect_to performers_path if Performers::YearPage.unfinished?(year)

    @page = Performers::YearPage.build(year: year)
  end
end
