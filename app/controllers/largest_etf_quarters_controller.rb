# frozen_string_literal: true

class LargestEtfQuartersController < ApplicationController
  include QuarterAddress

  def show
    quarter = quarter_from(params[:year], params[:quarter])
    return redirect_to largest_etfs_path if LargestEtfs::PeriodPage.unfinished_quarter?(quarter)

    @page = LargestEtfs::PeriodPage.for_quarter(quarter)
  end
end
