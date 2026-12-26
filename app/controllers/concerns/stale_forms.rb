# frozen_string_literal: true

# A form whose token is no longer the session's: its page was open for too long, or someone signed in or out since.
module StaleForms
  extend ActiveSupport::Concern

  included do
    rescue_from ActionController::InvalidAuthenticityToken, with: :answer_stale_form
    helper_method :page_of_the_form
  end

  private

  def answer_stale_form(error)
    # Devise allows the posted password before the token is checked: reading current_user would sign its owner in.
    request.env.delete("devise.allow_params_authentication")
    # Another site's form comes without our cookies: a session started for its answer would replace the reader's own.
    raise error unless request.origin == request.base_url

    switch_locale do
      respond_to do |format|
        format.any(:html, :turbo_stream) { render "errors/stale_form", status: :unprocessable_content }
        format.any { head :unprocessable_content }
      end
    end
  end

  def page_of_the_form = url_from(request.referer) || root_url
end
