# frozen_string_literal: true

class PerformerMonthsController < ApplicationController
  def show
    month = Date.new(params[:performer_year].to_i, params[:month].to_i)
    return redirect_to performers_path if Performers::MonthPage.unfinished?(month)

    @page = Performers::MonthPage.build(month: month)
  end
end
