# frozen_string_literal: true

# Safari forgets a cookie written by a script after 7 days, so the server writes it again.
module ClosedLaunchOffer
  extend ActiveSupport::Concern

  COOKIE = :launch_offer_closed
  BY_SCRIPT = "script"
  BY_SERVER = "server"
  KEPT_FOR = 30.days

  included do
    before_action :keep_launch_offer_closed
  end

  private

  def keep_launch_offer_closed
    return if cookies[COOKIE] != BY_SCRIPT

    cookies[COOKIE] = { value: BY_SERVER, expires: KEPT_FOR, same_site: :lax }
  end
end
