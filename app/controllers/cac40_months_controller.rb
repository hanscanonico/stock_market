# frozen_string_literal: true

class Cac40MonthsController < ApplicationController
  def show
    month = Date.new(params[:year].to_i, params[:month].to_i)
    return redirect_to cac40_stocks_path if Cac40Stocks::MonthPage.unfinished?(month)

    @page = Cac40Stocks::MonthPage.build(month: month)
  end
end
