# frozen_string_literal: true

module Users
  class GoogleConnectionsController < ApplicationController
    before_action :authenticate_user!

    def destroy
      current_user.update!(google_uid: nil)
      redirect_to edit_user_registration_path, notice: t("devise.omniauth_callbacks.disconnected", kind: "Google"),
                                               status: :see_other
    end
  end
end
