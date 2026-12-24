# frozen_string_literal: true

class PerformerMonthsController < ApplicationController
  def show
    month = Date.new(params[:performer_year].to_i, params[:month].to_i)
    return redirect_to performers_path if Performers::PeriodPage.unfinished_month?(month)

    @page = Performers::PeriodPage.for_month(month)
  end
end
