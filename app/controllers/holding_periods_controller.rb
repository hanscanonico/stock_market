# frozen_string_literal: true

class HoldingPeriodsController < ApplicationController
  def index
    @page = HoldingPeriods::IndexPage.build
  end
end
