# frozen_string_literal: true

class PerformersController < ApplicationController
  def index
    @page = Performers::IndexPage.build
  end

  def show
    year = params[:year].to_i
    return redirect_to performers_path if Performers::PeriodPage.unfinished_year?(year)

    @page = Performers::PeriodPage.for_year(year)
  end
end
