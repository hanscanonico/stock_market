# frozen_string_literal: true

class ReadyScreensController < ApplicationController
  def show
    @page = Screeners::ReadyScreenPage.build(screen: Screeners::ReadyScreen.find(params.expect(:slug)))
  end
end
