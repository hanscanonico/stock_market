# frozen_string_literal: true

class RecordDaysController < ApplicationController
  include FollowsIndexes

  def show
    @page = RecordDays::ShowPage.build(symbol: params[:symbol])
    follow([@page])
  end
end
