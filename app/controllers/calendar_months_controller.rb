# frozen_string_literal: true

class CalendarMonthsController < ApplicationController
  def index
    @page = CalendarMonths::IndexPage.build
  end
end
