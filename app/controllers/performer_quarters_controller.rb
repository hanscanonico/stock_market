# frozen_string_literal: true

class PerformerQuartersController < ApplicationController
  include QuarterAddress

  def show
    quarter = quarter_from(params[:performer_year], params[:quarter])
    return redirect_to performers_path if Performers::QuarterPage.unfinished?(quarter)

    @page = Performers::QuarterPage.build(quarter: quarter)
  end
end
