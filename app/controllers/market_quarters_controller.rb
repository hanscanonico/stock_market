# frozen_string_literal: true

class MarketQuartersController < ApplicationController
  include QuarterAddress

  def show
    quarter = quarter_from(params[:market_year], params[:quarter])
    return redirect_to markets_path if Markets::QuarterPage.unfinished?(quarter)

    @page = Markets::QuarterPage.build(quarter: quarter)
  end
end
