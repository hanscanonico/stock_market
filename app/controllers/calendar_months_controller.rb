# frozen_string_literal: true

class CalendarMonthsController < ApplicationController
  include FollowsIndexes

  def index
    @page = CalendarMonths::IndexPage.build
    follow(@page.indexes)
  end
end
