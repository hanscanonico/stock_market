# frozen_string_literal: true

class ReadyScreensController < ApplicationController
  include QuoteRequests

  before_action -> { return_after_sign_in(screeners_path) }, unless: :user_signed_in?

  def show
    screen = Screeners::ReadyScreen.find(params.expect(:slug))
    return show_card(screen) if turbo_frame_request_id == Screeners::ReadyScreenPage::FRAME

    @page = Screeners::ReadyScreenPage.build(screen: screen)
    ask_as_the_page_opens { ask_for_list(@page) }
  end

  private

  # Part of the screener's front page, whose links work without its frame too.
  def show_card(screen)
    render partial: "screeners/preview", formats: :html, locals: { page: Screeners::ReadyScreenPage.preview(screen) }
  end
end
