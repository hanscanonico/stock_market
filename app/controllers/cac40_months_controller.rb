# frozen_string_literal: true

class Cac40MonthsController < ApplicationController
  def show
    month = Date.new(params[:year].to_i, params[:month].to_i)
    return redirect_to cac40_stocks_path if Cac40Stocks::PeriodPage.unfinished_month?(month)

    @page = Cac40Stocks::PeriodPage.for_month(month)
  end
end
