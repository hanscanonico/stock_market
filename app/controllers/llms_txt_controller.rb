# frozen_string_literal: true

# Not ApplicationController: allow_browser would answer 406 to a crawler with an old-looking user agent.
class LlmsTxtController < ActionController::API
  def show
    expires_in 1.hour, public: true
    render plain: LlmsTxt::DocumentService.call
  end
end
