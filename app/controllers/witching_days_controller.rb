# frozen_string_literal: true

class WitchingDaysController < ApplicationController
  def index
    @page = WitchingDays::IndexPage.build
  end
end
