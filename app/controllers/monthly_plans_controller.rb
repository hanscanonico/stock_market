# frozen_string_literal: true

class MonthlyPlansController < ApplicationController
  def index
    @page = MonthlyPlans::IndexPage.build
  end
end
