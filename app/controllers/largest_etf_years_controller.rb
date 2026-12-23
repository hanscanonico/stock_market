# frozen_string_literal: true

class LargestEtfYearsController < ApplicationController
  def show
    year = params[:year].to_i
    return redirect_to largest_etfs_path if LargestEtfs::PeriodPage.unfinished_year?(year)

    @page = LargestEtfs::PeriodPage.for_year(year)
  end
end
