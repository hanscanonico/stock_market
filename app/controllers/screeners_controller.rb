# frozen_string_literal: true

class ScreenersController < ApplicationController
  before_action :authenticate_user!

  def index
    @screener = Screeners::IndexPage.build(params: screener_params, ability: current_ability)
    @pagy, @results = pagy(@screener.matches) if @screener.submitted? && !@screener.locked?
  end

  private

  def screener_params
    params.permit(:category, :sort, :indicator_kind, :period, :output,
                  :comparator, :threshold, :compare_kind, :compare_period,
                  :compare_output, params: {})
  end
end
