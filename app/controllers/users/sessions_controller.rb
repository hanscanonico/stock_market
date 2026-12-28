# frozen_string_literal: true

module Users
  class SessionsController < Devise::SessionsController
    # The box starts ticked. A form that comes back with an error keeps it as its reader left it.
    def new
      super { |user| user.remember_me = true if user.remember_me.nil? }
    end

    def destroy
      current_user.update_columns(session_token: SecureRandom.hex)
      super
    end
  end
end
