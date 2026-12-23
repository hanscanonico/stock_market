# frozen_string_literal: true

class MarketMonthsController < ApplicationController
  def show
    month = Date.new(params[:market_year].to_i, params[:month].to_i)
    return redirect_to markets_path if Markets::MonthPage.unfinished?(month)

    @page = Markets::MonthPage.build(month: month)
  end
end
