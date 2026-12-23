# frozen_string_literal: true

class LargestEtfMonthsController < ApplicationController
  def show
    month = Date.new(params[:year].to_i, params[:month].to_i)
    return redirect_to largest_etfs_path if LargestEtfs::MonthPage.unfinished?(month)

    @page = LargestEtfs::MonthPage.build(month: month)
  end
end
