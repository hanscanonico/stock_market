# frozen_string_literal: true

class Cac40YearsController < ApplicationController
  def show
    year = params[:year].to_i
    return redirect_to cac40_stocks_path if Cac40Stocks::PeriodPage.unfinished_year?(year)

    @page = Cac40Stocks::PeriodPage.for_year(year)
  end
end
