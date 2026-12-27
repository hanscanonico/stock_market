# frozen_string_literal: true

module Users
  class ConnectedAssistantsController < ApplicationController
    before_action :authenticate_user!

    def destroy
      assistant = Doorkeeper::Application.authorized_for(current_user).find(params.expect(:id))
      Doorkeeper::Application.revoke_tokens_and_grants_for(assistant.id, current_user)
      redirect_to users_access_tokens_path, status: :see_other,
                                            notice: t("connected_assistants.disconnected",
                                                      name: Assistants::Identity.of(assistant).name)
    end
  end
end
