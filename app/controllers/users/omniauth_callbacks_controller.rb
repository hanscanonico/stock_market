# frozen_string_literal: true

module Users
  class OmniauthCallbacksController < Devise::OmniauthCallbacksController
    KIND = "Google"

    # The callback arrives from Google's sign-in page, which is no source.
    skip_before_action :remember_signup_source

    def google_oauth2
      result = GoogleSignInService.call(auth: request.env["omniauth.auth"], current_user:, signup_source:)
      send(:"after_#{result.outcome}", result.user)
    end

    private

    def after_signed_in(user)
      set_flash_message(:notice, :success, kind: KIND) if is_navigational_format?
      sign_in_and_redirect user, event: :authentication
    end

    def after_signed_up(user)
      record_analytics_consent(user)
      forget_signup_source
      %i[signed_up email_confirmed].each do |event|
        Funnel::TrackService.call(user:, event:, properties: { signup_method: "google" })
      end
      after_signed_in(user)
    end

    def after_email_taken(_user)
      redirect_to new_user_session_path, alert: t("devise.omniauth_callbacks.email_taken", kind: KIND)
    end

    # Connecting replaced the password, which would otherwise end this session.
    def after_connected(user)
      bypass_sign_in(user)
      redirect_to edit_user_registration_path, notice: t("devise.omniauth_callbacks.connected", kind: KIND)
    end

    def after_uid_taken(_user)
      redirect_to edit_user_registration_path, alert: t("devise.omniauth_callbacks.uid_taken", kind: KIND)
    end

    def after_unverified_email(_user)
      redirect_to new_user_session_path, alert: t("devise.omniauth_callbacks.unverified_email", kind: KIND)
    end

    def after_invalid(_user)
      redirect_to new_user_session_path, alert: t("devise.omniauth_callbacks.invalid", kind: KIND)
    end

    def after_omniauth_failure_path_for(scope)
      user_signed_in? ? edit_user_registration_path : super
    end
  end
end
