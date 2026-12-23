# frozen_string_literal: true

class Cac40QuartersController < ApplicationController
  include QuarterAddress

  def show
    quarter = quarter_from(params[:year], params[:quarter])
    return redirect_to cac40_stocks_path if Cac40Stocks::PeriodPage.unfinished_quarter?(quarter)

    @page = Cac40Stocks::PeriodPage.for_quarter(quarter)
  end
end
