# frozen_string_literal: true

# Not a file in public/: Cloudflare would keep it for the year that production gives those, stale rules included.
class RobotsTxtController < ActionController::API
  RULES = Rails.root.join("config/robots.txt")

  def show
    expires_in 1.hour, public: true
    render plain: RULES.read
  end
end
