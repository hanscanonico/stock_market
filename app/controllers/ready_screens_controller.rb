# frozen_string_literal: true

class ReadyScreensController < ApplicationController
  include QuoteRequests

  def show
    @page = Screeners::ReadyScreenPage.build(screen: Screeners::ReadyScreen.find(params.expect(:slug)))
    ask_as_the_page_opens { ask_for_list(@page.list) }
  end
end
