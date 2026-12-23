# frozen_string_literal: true

class LargestEtfMonthsController < ApplicationController
  def show
    month = Date.new(params[:year].to_i, params[:month].to_i)
    return redirect_to largest_etfs_path if LargestEtfs::PeriodPage.unfinished_month?(month)

    @page = LargestEtfs::PeriodPage.for_month(month)
  end
end
