# frozen_string_literal: true

module Oauth
  class AuthorizationsController < Doorkeeper::AuthorizationsController
    layout "application"

    before_action :no_store
    helper_method :consent

    private

    def after_successful_authorization(_context)
      super
      AccountMailer.assistant_connected(current_user, consent.name).deliver_later
    end

    def consent = @consent ||= Assistants::ConsentPage.build(pre_auth: pre_auth, user: current_user)
  end
end
