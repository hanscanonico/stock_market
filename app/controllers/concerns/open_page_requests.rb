# frozen_string_literal: true

# Requests that an open page makes on its own are no sign of its reader: they don't extend the session, and find it
# ended without a redirect, which would have the member sent to this address after signing in again.
module OpenPageRequests
  extend ActiveSupport::Concern

  included do
    prepend_before_action :leave_the_session_alone
  end

  private

  def leave_the_session_alone
    request.env["devise.skip_trackable"] = true
    catch(:warden) { user_signed_in? }
  end

  # The page stops asking when it gets this answer.
  def members_only
    head :no_content unless user_signed_in?
  end
end
