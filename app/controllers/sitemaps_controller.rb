# frozen_string_literal: true

# Not ApplicationController: allow_browser would answer 406 to a crawler with an old-looking user agent.
class SitemapsController < ActionController::API
  def show
    render xml: Sitemaps::DocumentService.call
  end
end
