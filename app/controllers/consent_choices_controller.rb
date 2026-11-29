# frozen_string_literal: true

# The banner posts here without cookies, so there is no session to hold a CSRF token (docs/adr/0008-funnel-events.md).
class ConsentChoicesController < ApplicationController
  skip_forgery_protection

  def create
    ConsentTally.record(params[:choice].to_s)
    head :no_content
  rescue ArgumentError
    head :unprocessable_content
  end
end
