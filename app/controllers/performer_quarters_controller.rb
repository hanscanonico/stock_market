# frozen_string_literal: true

class PerformerQuartersController < ApplicationController
  include QuarterAddress

  def show
    quarter = quarter_from(params[:performer_year], params[:quarter])
    return redirect_to performers_path if Performers::PeriodPage.unfinished_quarter?(quarter)

    @page = Performers::PeriodPage.for_quarter(quarter)
  end
end
