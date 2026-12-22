# frozen_string_literal: true

class WeekdaysController < ApplicationController
  def index
    @page = Weekdays::IndexPage.build
  end
end
