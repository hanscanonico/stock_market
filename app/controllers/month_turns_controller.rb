# frozen_string_literal: true

class MonthTurnsController < ApplicationController
  def index
    @page = MonthTurns::IndexPage.build
  end
end
