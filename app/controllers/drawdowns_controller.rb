# frozen_string_literal: true

class DrawdownsController < ApplicationController
  include FollowsIndexes

  def show
    @page = Drawdowns::ShowPage.build(symbol: params[:symbol])
    follow([@page])
  end
end
