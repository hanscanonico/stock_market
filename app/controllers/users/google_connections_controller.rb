# frozen_string_literal: true

module Users
  class GoogleConnectionsController < ApplicationController
    before_action :authenticate_user!

    # Google stays connected until the emailed link is used: see Users::PasswordsController.
    def destroy
      current_user.send_reset_password_instructions
      notice = t("devise.omniauth_callbacks.disconnect_requested", kind: "Google")
      redirect_to edit_user_registration_path, notice:, status: :see_other
    end
  end
end
